package middleware

import (
	"crypto/sha256"
	"encoding/hex"
	"net/http"
	"net/http/httptest"
	"testing"
)

type mockCreds struct {
	allow map[string]bool
}

func (m mockCreds) HasActiveCredential(owner, credType, jurisdiction string) (bool, error) {
	return m.allow[owner+":"+credType+":"+jurisdiction], nil
}

func TestSoulboundAndX402(t *testing.T) {
	dossier := []byte(`{"license":"EC-13009999","status":"active"}`)
	sum := sha256.Sum256(dossier)
	validHash := hex.EncodeToString(sum[:])

	expectedHash := validHash
	handler := SoulboundAndX402(Config{
		CredType:     "MASTER_ELEC",
		Jurisdiction: "FL",
		Network:      "gno:onyx-1",
		Asset:        "ugnot",
		AmountAtomic: "100000",
		PayTo:        "g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne",
		Creds: mockCreds{allow: map[string]bool{
			"g1valid:MASTER_ELEC:FL": true,
		}},
		Receipts: NewMemoryReceiptStore(),
		ExpectedSHA256: func(r *http.Request) (string, []byte, error) {
			return expectedHash, dossier, nil
		},
	})(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusOK)
		_, _ = w.Write(dossier)
	}))

	// 1. Missing Soulbound badge -> 403 (before 402 payment)
	req := httptest.NewRequest(http.MethodGet, "/dossier", nil)
	req.Header.Set("X-Caller-Address", "g1unverified")
	rec := httptest.NewRecorder()
	handler.ServeHTTP(rec, req)
	if rec.Code != http.StatusForbidden {
		t.Fatalf("expected 403 for unverified caller, got %d", rec.Code)
	}

	// 2. Valid badge, no receipt -> 402 + PAYMENT-REQUIRED
	req = httptest.NewRequest(http.MethodGet, "/dossier", nil)
	req.Header.Set("X-Caller-Address", "g1valid")
	rec = httptest.NewRecorder()
	handler.ServeHTTP(rec, req)
	if rec.Code != http.StatusPaymentRequired || rec.Header().Get("PAYMENT-REQUIRED") == "" {
		t.Fatalf("expected 402 with PAYMENT-REQUIRED header, got %d", rec.Code)
	}

	// 3. Valid badge + fresh receipt + matching SHA-256 -> 200
	req = httptest.NewRequest(http.MethodGet, "/dossier", nil)
	req.Header.Set("X-Caller-Address", "g1valid")
	req.Header.Set("X-Payment-Receipt", "tx-hash-001")
	rec = httptest.NewRecorder()
	handler.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200 for paid & verified caller, got %d", rec.Code)
	}

	// 4. Replayed receipt -> 409
	req = httptest.NewRequest(http.MethodGet, "/dossier", nil)
	req.Header.Set("X-Caller-Address", "g1valid")
	req.Header.Set("X-Payment-Receipt", "tx-hash-001")
	rec = httptest.NewRecorder()
	handler.ServeHTTP(rec, req)
	if rec.Code != http.StatusConflict {
		t.Fatalf("expected 409 on replayed receipt, got %d", rec.Code)
	}

	// 5. Tampered SHA-256 -> 422
	expectedHash = "deadbeef"
	req = httptest.NewRequest(http.MethodGet, "/dossier", nil)
	req.Header.Set("X-Caller-Address", "g1valid")
	req.Header.Set("X-Payment-Receipt", "tx-hash-002")
	rec = httptest.NewRecorder()
	handler.ServeHTTP(rec, req)
	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("expected 422 on sha256 mismatch, got %d", rec.Code)
	}
}
