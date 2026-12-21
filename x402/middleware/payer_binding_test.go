package middleware

import (
	"encoding/base64"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"
)

func makeSigHeader(payload map[string]any) string {
	b, _ := json.Marshal(payload)
	return base64.StdEncoding.EncodeToString(b)
}

func TestPayerBindingGate(t *testing.T) {
	creds := mockCreds{allow: map[string]bool{
		"g1valid:MASTER_ELEC:FL": true,
	}}
	h := PayerBindingGate(creds, "MASTER_ELEC", "FL")(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusOK)
	}))

	// 1. Spoofed X-Caller-Address (valid badge in header, attacker signed payment) -> 403
	req := httptest.NewRequest(http.MethodGet, "/dossier", nil)
	req.Header.Set("X-Caller-Address", "g1valid")
	req.Header.Set("PAYMENT-SIGNATURE", makeSigHeader(map[string]any{
		"x402Version": 2,
		"payload":     map[string]any{"payer": "g1attacker"},
	}))
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)
	if rec.Code != http.StatusForbidden {
		t.Fatalf("expected 403 on spoofed caller, got %d", rec.Code)
	}

	// 2. Missing PAYMENT-SIGNATURE -> 403 (fail-closed)
	req = httptest.NewRequest(http.MethodGet, "/dossier", nil)
	req.Header.Set("X-Caller-Address", "g1valid")
	rec = httptest.NewRecorder()
	h.ServeHTTP(rec, req)
	if rec.Code != http.StatusForbidden {
		t.Fatalf("expected 403 on missing signature, got %d", rec.Code)
	}

	// 3. Matching payer without active badge -> 403
	req = httptest.NewRequest(http.MethodGet, "/dossier", nil)
	req.Header.Set("X-Caller-Address", "g1revoked")
	req.Header.Set("PAYMENT-SIGNATURE", makeSigHeader(map[string]any{
		"x402Version": 2,
		"payload":     map[string]any{"payer": "g1revoked"},
	}))
	rec = httptest.NewRecorder()
	h.ServeHTTP(rec, req)
	if rec.Code != http.StatusForbidden {
		t.Fatalf("expected 403 for uncredentialed payer, got %d", rec.Code)
	}

	// 4. Matching payer WITH active badge -> 200
	req = httptest.NewRequest(http.MethodGet, "/dossier", nil)
	req.Header.Set("X-Caller-Address", "g1valid")
	req.Header.Set("PAYMENT-SIGNATURE", makeSigHeader(map[string]any{
		"x402Version": 2,
		"payload":     map[string]any{"payer": "g1valid"},
	}))
	rec = httptest.NewRecorder()
	h.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200 for verified matching payer, got %d", rec.Code)
	}
}
