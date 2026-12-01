package main

import (
	"crypto/ed25519"
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"strings"
	"testing"
	"time"
)

func makeTestProof(vaultID uint64, milestoneID int, tier InspectionTier, hash1, hash2 string) *InspectionProofV11 {
	return &InspectionProofV11{
		SchemaVersion:  ProofSchemaV11,
		VaultID:        vaultID,
		MilestoneID:    milestoneID,
		LocationID:     "US-FL-ALACHUA-01234",
		InspectionTier: tier,
		CapturedAt:     time.Now().UTC().Add(-10 * time.Minute).Format(time.RFC3339),
		Checklist: []ChecklistItem{
			{Item: "Framing plumb and braced", Passed: true},
			{Item: "Panel grounding verified", Passed: true},
		},
		Media: []MediaEvidence{
			{Role: "wide", URI: "ipfs://QmWideInspectionPhoto12345", SHA256: hash1},
			{Role: "closeup", URI: "ipfs://QmCloseupInspectionPhoto67890", SHA256: hash2},
		},
	}
}

func TestProofVerifierValidMunicipalAndReplayBlocked(t *testing.T) {
	pub, priv, err := ed25519.GenerateKey(rand.Reader)
	if err != nil {
		t.Fatalf("keygen failed: %v", err)
	}
	pubHex := hex.EncodeToString(pub)

	v := NewProofVerifier([]string{pubHex}, 24*time.Hour)

	h1 := strings.Repeat("a", 64)
	h2 := strings.Repeat("b", 64)
	p := makeTestProof(1, 0, TierMunicipal, h1, h2)
	p.Attestation = &InspectorAttestation{
		InspectorID:  "ALACHUA-INSP-42",
		PublicKeyHex: pubHex,
		Result:       "PASS",
		SignedAt:     time.Now().UTC().Format(time.RFC3339),
	}
	sig := ed25519.Sign(priv, CanonicalAttestationMessage(p))
	p.Attestation.SignatureHex = hex.EncodeToString(sig)

	raw, _ := json.Marshal(p)
	if _, err := v.VerifyJSON(raw, 1, 0); err != nil {
		t.Fatalf("expected valid municipal proof, got error: %v", err)
	}

	// Replay same media hash on a different milestone must fail closed.
	pReplay := makeTestProof(1, 1, TierDraw, h1, strings.Repeat("c", 64))
	rawReplay, _ := json.Marshal(pReplay)
	if _, err := v.VerifyJSON(rawReplay, 1, 1); err == nil || !strings.Contains(err.Error(), "replay") {
		t.Fatalf("expected replay error, got: %v", err)
	}
}

func TestProofVerifierRejectsMissingOrTamperedAttestation(t *testing.T) {
	pub, priv, _ := ed25519.GenerateKey(rand.Reader)
	pubHex := hex.EncodeToString(pub)
	v := NewProofVerifier([]string{pubHex}, 24*time.Hour)

	// Missing attestation on municipal tier.
	p := makeTestProof(2, 0, TierMunicipal, strings.Repeat("d", 64), strings.Repeat("e", 64))
	raw, _ := json.Marshal(p)
	if _, err := v.VerifyJSON(raw, 2, 0); err == nil {
		t.Fatalf("expected error for missing municipal attestation")
	}

	// Tampered signature.
	p.Attestation = &InspectorAttestation{
		InspectorID:  "ALACHUA-INSP-42",
		PublicKeyHex: pubHex,
		Result:       "PASS",
		SignedAt:     time.Now().UTC().Format(time.RFC3339),
		SignatureHex: hex.EncodeToString(ed25519.Sign(priv, []byte("wrong-payload"))),
	}
	rawTampered, _ := json.Marshal(p)
	if _, err := v.VerifyJSON(rawTampered, 2, 0); err == nil || !strings.Contains(err.Error(), "signature") {
		t.Fatalf("expected signature verification error, got: %v", err)
	}
}
