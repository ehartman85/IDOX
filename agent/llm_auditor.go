package main

import (
	"bytes"
	"context"
	"encoding/base64"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"strings"
	"time"
)

const (
	defaultMaxProofBytes = 5 << 20 // 5 MiB safety cap
	maxTextProofChars    = 12000
	maxOnChainNoteChars  = 160
)

type LLMAuditor struct {
	Endpoint      string
	APIKey        string
	Model         string
	IPFSGateway   string
	MinConfidence float64
	MaxProofBytes int64
	HTTP          *http.Client
}

func NewLLMAuditor(endpoint, apiKey, model, ipfsGateway string, minConfidence float64) *LLMAuditor {
	if ipfsGateway == "" {
		ipfsGateway = "https://ipfs.io/ipfs/"
	}
	if minConfidence <= 0 || minConfidence > 1 {
		minConfidence = 0.80
	}
	return &LLMAuditor{
		Endpoint:      endpoint,
		APIKey:        apiKey,
		Model:         model,
		IPFSGateway:   strings.TrimRight(ipfsGateway, "/") + "/",
		MinConfidence: minConfidence,
		MaxProofBytes: defaultMaxProofBytes,
		HTTP:          &http.Client{Timeout: 45 * time.Second},
	}
}

type fetchedProof struct {
	TextMeta    string
	ImageData   string // data:<mime>;base64,...
	ContentType string
}

func (a *LLMAuditor) Audit(ctx context.Context, item SubmittedItem) (AuditDecision, error) {
	cid, err := parseIPFSCID(item.ProofHash)
	if err != nil {
		return AuditDecision{Approved: false, Reason: err.Error()}, nil
	}

	proof, err := a.fetchIPFSProof(ctx, cid, true)
	if err != nil {
		return AuditDecision{Approved: false, Reason: fmt.Sprintf("proof fetch failed: %v", err)}, nil
	}

	verdict, err := a.callLLM(ctx, item, proof)
	if err != nil {
		return AuditDecision{}, err
	}

	if !verdict.Approved {
		reason := strings.TrimSpace(verdict.Reason)
		if reason == "" {
			reason = "LLM auditor rejected proof"
		}
		return AuditDecision{Approved: false, Reason: reason}, nil
	}

	if verdict.Confidence < a.MinConfidence {
		return AuditDecision{
			Approved: false,
			Reason:   fmt.Sprintf("confidence %.2f below threshold %.2f (%s)", verdict.Confidence, a.MinConfidence, verdict.Reason),
		}, nil
	}

	note := sanitizeAuditNote(verdict.AuditNote, verdict.Reason, verdict.Confidence)
	return AuditDecision{
		Approved:  true,
		Reason:    verdict.Reason,
		AuditNote: note,
	}, nil
}

func parseIPFSCID(uri string) (string, error) {
	if !strings.HasPrefix(uri, "ipfs://") {
		return "", fmt.Errorf("proof must use ipfs:// URI scheme")
	}
	cid := strings.TrimSpace(strings.TrimPrefix(uri, "ipfs://"))
	if len(cid) < 12 || (!strings.HasPrefix(cid, "Qm") && !strings.HasPrefix(cid, "bafy")) {
		return "", fmt.Errorf("invalid IPFS CID format")
	}
	return cid, nil
}

func (a *LLMAuditor) fetchIPFSProof(ctx context.Context, cid string, followNestedImage bool) (*fetchedProof, error) {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, a.IPFSGateway+cid, nil)
	if err != nil {
		return nil, err
	}
	resp, err := a.HTTP.Do(req)
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()

	if resp.StatusCode >= 400 {
		return nil, fmt.Errorf("gateway returned HTTP %d", resp.StatusCode)
	}

	limit := a.MaxProofBytes
	if limit <= 0 {
		limit = defaultMaxProofBytes
	}
	raw, err := io.ReadAll(io.LimitReader(resp.Body, limit+1))
	if err != nil {
		return nil, err
	}
	if int64(len(raw)) > limit {
		return nil, fmt.Errorf("payload exceeds %d byte limit", limit)
	}
	if len(raw) == 0 {
		return nil, fmt.Errorf("empty proof payload")
	}

	mime := detectProofMIME(resp.Header.Get("Content-Type"), raw)
	out := &fetchedProof{ContentType: mime}

	switch {
	case isSupportedImageMIME(mime):
		out.ImageData = "data:" + mime + ";base64," + base64.StdEncoding.EncodeToString(raw)
		return out, nil

	case strings.HasPrefix(mime, "text/") || mime == "application/json":
		text := string(raw)
		if len(text) > maxTextProofChars {
			text = text[:maxTextProofChars] + "\n...[truncated]"
		}
		out.TextMeta = text

		// If JSON metadata links to an inspection photo via ipfs://, fetch it too.
		if followNestedImage {
			if imgURI := extractNestedImageURI(raw); imgURI != "" {
				if imgCID, err := parseIPFSCID(imgURI); err == nil {
					if imgProof, err := a.fetchIPFSProof(ctx, imgCID, false); err == nil && imgProof.ImageData != "" {
						out.ImageData = imgProof.ImageData
					}
				}
			}
		}
		return out, nil

	default:
		return nil, fmt.Errorf("unsupported proof content type %q", mime)
	}
}

type llmVerdict struct {
	Approved   bool    `json:"approved"`
	Confidence float64 `json:"confidence"`
	Reason     string  `json:"reason"`
	AuditNote  string  `json:"audit_note"`
}

func (a *LLMAuditor) callLLM(ctx context.Context, item SubmittedItem, proof *fetchedProof) (*llmVerdict, error) {
	systemPrompt := `You are Idox's strict on-chain RWA construction milestone auditor.
Evaluate whether the submitted proof (metadata and/or inspection photo) credibly satisfies the milestone scope.
Fail closed: reject blurry, unrelated, incomplete, or suspicious proofs.
Respond ONLY with valid JSON matching:
{"approved": true|false, "confidence": 0.0-1.0, "reason": "concise rationale", "audit_note": "short on-chain summary <= 140 chars"}`

	userText := fmt.Sprintf(
		"Milestone Audit Request:\n- Vault ID: #%d\n- Milestone #%d: %s\n- Contractor: %s\n- Required Badge: %s (Verified On-Chain: %t)\n- Payout Allocation: %d ugnot\n- Proof URI: %s\n- Proof Content-Type: %s",
		item.VaultID, item.MilestoneID, item.Title, item.Contractor,
		item.RequiredBadge, item.HasBadge, item.Allocation, item.ProofHash, proof.ContentType,
	)
	if proof.TextMeta != "" {
		userText += "\n\nSubmitted Proof Metadata:\n" + proof.TextMeta
	}

	userContent := []map[string]any{
		{"type": "text", "text": userText},
	}
	if proof.ImageData != "" {
		userContent = append(userContent, map[string]any{
			"type": "image_url",
			"image_url": map[string]string{
				"url": proof.ImageData,
			},
		})
	}

	reqBody := map[string]any{
		"model":       a.Model,
		"temperature": 0,
		"response_format": map[string]string{
			"type": "json_object",
		},
		"messages": []map[string]any{
			{"role": "system", "content": systemPrompt},
			{"role": "user", "content": userContent},
		},
	}

	encoded, err := json.Marshal(reqBody)
	if err != nil {
		return nil, err
	}

	req, err := http.NewRequestWithContext(ctx, http.MethodPost, a.Endpoint, bytes.NewReader(encoded))
	if err != nil {
		return nil, err
	}
	req.Header.Set("Content-Type", "application/json")
	if a.APIKey != "" {
		req.Header.Set("Authorization", "Bearer "+a.APIKey)
	}

	resp, err := a.HTTP.Do(req)
	if err != nil {
		return nil, fmt.Errorf("LLM request failed: %w", err)
	}
	defer resp.Body.Close()

	body, err := io.ReadAll(resp.Body)
	if err != nil {
		return nil, err
	}
	if resp.StatusCode >= 400 {
		return nil, fmt.Errorf("LLM HTTP %d: %s", resp.StatusCode, strings.TrimSpace(string(body)))
	}

	var completion struct {
		Choices []struct {
			Message struct {
				Content string `json:"content"`
			} `json:"message"`
		} `json:"choices"`
	}
	if err := json.Unmarshal(body, &completion); err != nil {
		return nil, fmt.Errorf("decode LLM response: %w", err)
	}
	if len(completion.Choices) == 0 {
		return nil, fmt.Errorf("LLM returned zero choices")
	}

	rawJSON := stripJSONFences(completion.Choices[0].Message.Content)
	var verdict llmVerdict
	if err := json.Unmarshal([]byte(rawJSON), &verdict); err != nil {
		return nil, fmt.Errorf("parse LLM JSON verdict (%q): %w", rawJSON, err)
	}
	return &verdict, nil
}

func detectProofMIME(headerCT string, data []byte) string {
	ct := strings.TrimSpace(strings.Split(headerCT, ";")[0])
	if ct != "" && ct != "application/octet-stream" {
		return strings.ToLower(ct)
	}
	trimmed := bytes.TrimSpace(data)
	if len(trimmed) > 0 && (trimmed[0] == '{' || trimmed[0] == '[') && json.Valid(trimmed) {
		return "application/json"
	}
	detected := strings.Split(http.DetectContentType(data), ";")[0]
	return strings.ToLower(strings.TrimSpace(detected))
}

func isSupportedImageMIME(mime string) bool {
	switch mime {
	case "image/png", "image/jpeg", "image/webp", "image/gif":
		return true
	default:
		return false
	}
}

func extractNestedImageURI(raw []byte) string {
	var m map[string]any
	if err := json.Unmarshal(raw, &m); err != nil {
		return ""
	}
	for _, key := range []string{"image", "photo", "photo_uri", "image_uri"} {
		if v, ok := m[key].(string); ok && strings.HasPrefix(v, "ipfs://") {
			return v
		}
	}
	return ""
}

func stripJSONFences(s string) string {
	s = strings.TrimSpace(s)
	if strings.HasPrefix(s, "```") {
		if idx := strings.Index(s, "\n"); idx != -1 {
			s = s[idx+1:]
		}
		s = strings.TrimSuffix(strings.TrimSpace(s), "```")
	}
	return strings.TrimSpace(s)
}

func sanitizeAuditNote(note, fallback string, confidence float64) string {
	s := strings.TrimSpace(note)
	if s == "" {
		s = strings.TrimSpace(fallback)
	}
	if s == "" {
		s = "Verified by Idox LLM auditor"
	}
	s = strings.NewReplacer("\r", " ", "\n", " ", "|", "/").Replace(s)
	s = fmt.Sprintf("[LLM %.0f%%] %s", confidence*100, s)
	if len(s) > maxOnChainNoteChars {
		s = s[:maxOnChainNoteChars-3] + "..."
	}
	return s
}
