package main

import (
	"context"
	"encoding/base64"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

func TestLLMAuditorMultimodalAndFailClosed(t *testing.T) {
	// Minimal 1x1 transparent PNG
	pngBytes, _ := base64.StdEncoding.DecodeString(
		"iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=",
	)

	ipfs := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch r.URL.Path {
		case "/QmPhotoCID123456":
			w.Header().Set("Content-Type", "image/png")
			w.Write(pngBytes)
		case "/QmMetaWithPhoto123":
			w.Header().Set("Content-Type", "application/json")
			w.Write([]byte(`{"inspector":"Levy County","result":"PASSED","image":"ipfs://QmPhotoCID123456"}`))
		default:
			http.NotFound(w, r)
		}
	}))
	defer ipfs.Close()

	var nextReply string
	var sawImagePart bool
	llm := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		var body map[string]any
		json.NewDecoder(r.Body).Decode(&body)
		rawReq, _ := json.Marshal(body)
		sawImagePart = strings.Contains(string(rawReq), "data:image/png;base64,")

		resp := map[string]any{
			"choices": []map[string]any{
				{"message": map[string]string{"content": nextReply}},
			},
		}
		json.NewEncoder(w).Encode(resp)
	}))
	defer llm.Close()

	auditor := NewLLMAuditor(llm.URL, "test-key", "gpt-4o-mini", ipfs.URL+"/", 0.80)
	baseItem := SubmittedItem{
		VaultID: 2, MilestoneID: 1, Contractor: "g1contractor",
		RequiredBadge: "electrical_master", HasBadge: true,
		Allocation: 40_000_000, Title: "Rough Electrical",
		ProofHash: "ipfs://QmMetaWithPhoto123",
	}

	// 1. JSON metadata + nested IPFS photo -> approved
	nextReply = `{"approved":true,"confidence":0.94,"reason":"Panel wiring matches county inspection sign-off","audit_note":"Passed Levy County rough electrical sign-off & photo check"}`
	dec, err := auditor.Audit(context.Background(), baseItem)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if !dec.Approved || !sawImagePart {
		t.Fatalf("expected approval with attached image part (approved=%t sawImage=%t)", dec.Approved, sawImagePart)
	}
	if !strings.Contains(dec.AuditNote, "[LLM 94%]") {
		t.Fatalf("expected formatted LLM audit note, got %q", dec.AuditNote)
	}

	// 2. Low confidence -> fail closed
	nextReply = `{"approved":true,"confidence":0.62,"reason":"Photo too dark to read breaker labels","audit_note":"Uncertain"}`
	dec, err = auditor.Audit(context.Background(), baseItem)
	if err != nil || dec.Approved {
		t.Fatalf("expected low-confidence fail-closed rejection, got approved=%t err=%v", dec.Approved, err)
	}

	// 3. Explicit rejection
	nextReply = `{"approved":false,"confidence":0.95,"reason":"Missing grounding rod clamp in photo","audit_note":"Rejected"}`
	dec, err = auditor.Audit(context.Background(), baseItem)
	if err != nil || dec.Approved || !strings.Contains(dec.Reason, "grounding rod") {
		t.Fatalf("expected explicit rejection reason, got %+v err=%v", dec, err)
	}

	// 4. Missing IPFS CID -> rejects cleanly without error
	missing := baseItem
	missing.ProofHash = "ipfs://QmDoesNotExist9999"
	dec, err = auditor.Audit(context.Background(), missing)
	if err != nil || dec.Approved {
		t.Fatalf("expected clean rejection on 404 IPFS proof, got %+v err=%v", dec, err)
	}
}
