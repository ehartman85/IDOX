package main

import (
	"crypto/ed25519"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"strings"
	"sync"
	"time"
)

const ProofSchemaV11 = "idox.proof.v1.1"

type InspectionTier string

const (
	TierRoutine     InspectionTier = "routine"
	TierDraw        InspectionTier = "draw"
	TierMunicipal   InspectionTier = "municipal"
	TierEngineering InspectionTier = "engineering"
)

type ChecklistItem struct {
	Item   string `json:"item"`
	Passed bool   `json:"passed"`
	Notes  string `json:"notes,omitempty"`
}

type MediaEvidence struct {
	Role   string `json:"role"` // e.g., "wide", "closeup", "before", "after"
	URI    string `json:"uri"`  // ipfs://<cid>
	SHA256 string `json:"sha256"`
}

type InspectorAttestation struct {
	InspectorID  string `json:"inspector_id"`
	PublicKeyHex string `json:"public_key_hex"`
	Result       string `json:"result"` // "PASS" or "FAIL"
	SignedAt     string `json:"signed_at"`
	SignatureHex string `json:"signature_hex"`
}

type InspectionProofV11 struct {
	SchemaVersion  string                `json:"schema_version"`
	VaultID        uint64                `json:"vault_id"`
	MilestoneID    int                   `json:"milestone_id"`
	LocationID     string                `json:"location_id,omitempty"`
	InspectionTier InspectionTier        `json:"inspection_tier"`
	CapturedAt     string                `json:"captured_at"`
	Checklist      []ChecklistItem       `json:"checklist"`
	Media          []MediaEvidence       `json:"media"`
	Attestation    *InspectorAttestation `json:"attestation,omitempty"`
}

type ProofVerifier struct {
	mu                sync.Mutex
	seenMediaHashes   map[string]string
	trustedInspectors map[string]bool
	maxProofAge       time.Duration
	nowFunc           func() time.Time
}

func NewProofVerifier(trustedPubKeysHex []string, maxAge time.Duration) *ProofVerifier {
	if maxAge <= 0 {
		maxAge = 7 * 24 * time.Hour
	}
	trusted := make(map[string]bool, len(trustedPubKeysHex))
	for _, k := range trustedPubKeysHex {
		if norm := strings.ToLower(strings.TrimSpace(k)); norm != "" {
			trusted[norm] = true
		}
	}
	return &ProofVerifier{
		seenMediaHashes:   make(map[string]string),
		trustedInspectors: trusted,
		maxProofAge:       maxAge,
		nowFunc:           time.Now,
	}
}

func CanonicalAttestationMessage(p *InspectionProofV11) []byte {
	hashes := make([]string, len(p.Media))
	for i, m := range p.Media {
		hashes[i] = strings.ToLower(strings.TrimSpace(m.SHA256))
	}
	result := ""
	if p.Attestation != nil {
		result = strings.ToUpper(strings.TrimSpace(p.Attestation.Result))
	}
	msg := fmt.Sprintf("%s|%d|%d|%s|%s|%s|%s",
		p.SchemaVersion,
		p.VaultID,
		p.MilestoneID,
		p.InspectionTier,
		p.CapturedAt,
		result,
		strings.Join(hashes, ","),
	)
	return []byte(msg)
}

func (v *ProofVerifier) VerifyJSON(raw []byte, expectedVaultID uint64, expectedMilestoneID int) (*InspectionProofV11, error) {
	var p InspectionProofV11
	if err := json.Unmarshal(raw, &p); err != nil {
		return nil, fmt.Errorf("invalid proof JSON: %w", err)
	}

	if p.SchemaVersion != ProofSchemaV11 {
		return nil, fmt.Errorf("unsupported schema_version %q (want %q)", p.SchemaVersion, ProofSchemaV11)
	}
	if p.VaultID != expectedVaultID || p.MilestoneID != expectedMilestoneID {
		return nil, fmt.Errorf("proof bound to vault=%d milestone=%d (want vault=%d milestone=%d)",
			p.VaultID, p.MilestoneID, expectedVaultID, expectedMilestoneID)
	}

	switch p.InspectionTier {
	case TierRoutine, TierDraw, TierMunicipal, TierEngineering:
	default:
		return nil, fmt.Errorf("invalid inspection_tier %q", p.InspectionTier)
	}

	capturedAt, err := time.Parse(time.RFC3339, p.CapturedAt)
	if err != nil {
		return nil, fmt.Errorf("invalid captured_at timestamp: %w", err)
	}
	now := v.nowFunc().UTC()
	if capturedAt.After(now.Add(15 * time.Minute)) {
		return nil, fmt.Errorf("captured_at timestamp is in the future")
	}
	if now.Sub(capturedAt) > v.maxProofAge {
		return nil, fmt.Errorf("proof expired: captured %s ago", now.Sub(capturedAt).Round(time.Minute))
	}

	if len(p.Checklist) == 0 {
		return nil, fmt.Errorf("checklist cannot be empty")
	}
	for _, item := range p.Checklist {
		if strings.TrimSpace(item.Item) == "" {
			return nil, fmt.Errorf("checklist item name cannot be empty")
		}
		if !item.Passed {
			return nil, fmt.Errorf("checklist item failed: %s", item.Item)
		}
	}

	minMedia := 1
	if p.InspectionTier != TierRoutine {
		minMedia = 2
	}
	if len(p.Media) < minMedia {
		return nil, fmt.Errorf("tier %q requires at least %d media items, got %d", p.InspectionTier, minMedia, len(p.Media))
	}

	normHashes := make([]string, 0, len(p.Media))
	batchSeen := make(map[string]bool, len(p.Media))
	for _, m := range p.Media {
		if _, err := parseIPFSCID(m.URI); err != nil {
			return nil, fmt.Errorf("invalid media URI %q: %w", m.URI, err)
		}
		h := strings.ToLower(strings.TrimSpace(m.SHA256))
		if len(h) != 64 {
			return nil, fmt.Errorf("media sha256 must be 64 hex chars")
		}
		if _, err := hex.DecodeString(h); err != nil {
			return nil, fmt.Errorf("invalid media sha256 hex: %w", err)
		}
		if batchSeen[h] {
			return nil, fmt.Errorf("duplicate media sha256 within proof bundle: %s", h)
		}
		batchSeen[h] = true
		normHashes = append(normHashes, h)
	}

	requiresAttestation := p.InspectionTier == TierMunicipal || p.InspectionTier == TierEngineering
	if requiresAttestation && p.Attestation == nil {
		return nil, fmt.Errorf("tier %q requires a signed inspector attestation", p.InspectionTier)
	}
	if p.Attestation != nil {
		if err := v.verifyAttestation(&p); err != nil {
			return nil, err
		}
	}

	v.mu.Lock()
	defer v.mu.Unlock()
	binding := fmt.Sprintf("vault:%d/milestone:%d", expectedVaultID, expectedMilestoneID)
	for _, h := range normHashes {
		if prev, exists := v.seenMediaHashes[h]; exists && prev != binding {
			return nil, fmt.Errorf("media replay detected: hash %s already used in %s", h, prev)
		}
	}
	for _, h := range normHashes {
		v.seenMediaHashes[h] = binding
	}

	return &p, nil
}

func (v *ProofVerifier) verifyAttestation(p *InspectionProofV11) error {
	att := p.Attestation
	if strings.ToUpper(strings.TrimSpace(att.Result)) != "PASS" {
		return fmt.Errorf("inspector attestation did not pass (result=%q)", att.Result)
	}

	pubHex := strings.ToLower(strings.TrimSpace(att.PublicKeyHex))
	if len(v.trustedInspectors) > 0 && !v.trustedInspectors[pubHex] {
		return fmt.Errorf("untrusted inspector public key %s", pubHex)
	}

	pubBytes, err := hex.DecodeString(pubHex)
	if err != nil || len(pubBytes) != ed25519.PublicKeySize {
		return fmt.Errorf("invalid inspector ed25519 public key")
	}

	sigBytes, err := hex.DecodeString(strings.TrimSpace(att.SignatureHex))
	if err != nil || len(sigBytes) != ed25519.SignatureSize {
		return fmt.Errorf("invalid ed25519 signature")
	}

	msg := CanonicalAttestationMessage(p)
	if !ed25519.Verify(ed25519.PublicKey(pubBytes), msg, sigBytes) {
		return fmt.Errorf("inspector signature verification failed")
	}
	return nil
}
