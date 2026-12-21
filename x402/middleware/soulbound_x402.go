package middleware

import (
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"net/http"
	"strings"
	"sync"
	"time"
)

// CredChecker verifies active Soulbound badges against idox_creds.HasActiveCredential.
type CredChecker interface {
	HasActiveCredential(owner, credType, jurisdiction string) (bool, error)
}

type ReceiptStore interface {
	ClaimOnce(receipt string, ttl time.Duration) (bool, error)
}

// MemoryReceiptStore is an in-memory replay guard (swap for Redis/SQLite in prod).
type MemoryReceiptStore struct {
	mu   sync.Mutex
	seen map[string]time.Time
}

func NewMemoryReceiptStore() *MemoryReceiptStore {
	return &MemoryReceiptStore{seen: make(map[string]time.Time)}
}

func (m *MemoryReceiptStore) ClaimOnce(receipt string, ttl time.Duration) (bool, error) {
	now := time.Now()
	m.mu.Lock()
	defer m.mu.Unlock()
	for k, exp := range m.seen {
		if now.After(exp) {
			delete(m.seen, k)
		}
	}
	if exp, ok := m.seen[receipt]; ok && now.Before(exp) {
		return false, nil
	}
	m.seen[receipt] = now.Add(ttl)
	return true, nil
}

type Config struct {
	CredType       string // e.g. "MASTER_ELEC" or "gc_license"
	Jurisdiction   string // e.g. "FL" or "US-FL-ALACHUA"
	Network        string // e.g. "gno:onyx-1" or "eip155:5042"
	Asset          string // e.g. "ugnot" or Arc USDC contract
	AmountAtomic   string // e.g. "100000" (0.1 GNOT)
	PayTo          string
	ReceiptTTL     time.Duration
	Creds          CredChecker
	Receipts       ReceiptStore
	ExpectedSHA256 func(r *http.Request) (string, []byte, error)
}

func SoulboundAndX402(cfg Config) func(http.Handler) http.Handler {
	ttl := cfg.ReceiptTTL
	if ttl == 0 {
		ttl = 24 * time.Hour
	}
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			caller := strings.TrimSpace(r.Header.Get("X-Caller-Address"))
			if caller == "" {
				http.Error(w, "missing X-Caller-Address", http.StatusBadRequest)
				return
			}

			// 1. Soulbound gate before payment settlement (fail fast so unauthorized callers don't pay).
			ok, err := cfg.Creds.HasActiveCredential(caller, cfg.CredType, cfg.Jurisdiction)
			if err != nil {
				http.Error(w, "credential check failed", http.StatusBadGateway)
				return
			}
			if !ok {
				http.Error(w, "missing or revoked soulbound credential", http.StatusForbidden)
				return
			}

			// 2. x402 receipt + replay guard.
			receipt := strings.TrimSpace(r.Header.Get("X-Payment-Receipt"))
			if receipt == "" {
				challenge, _ := json.Marshal(map[string]any{
					"x402Version": 2,
					"accepts": []map[string]any{{
						"scheme":            "exact",
						"network":           cfg.Network,
						"asset":             cfg.Asset,
						"maxAmountRequired": cfg.AmountAtomic,
						"payTo":             cfg.PayTo,
					}},
				})
				w.Header().Set("PAYMENT-REQUIRED", string(challenge))
				w.WriteHeader(http.StatusPaymentRequired)
				return
			}

			claimed, err := cfg.Receipts.ClaimOnce(receipt, ttl)
			if err != nil || !claimed {
				http.Error(w, "replayed or invalid payment receipt", http.StatusConflict)
				return
			}

			// 3. Optional bundle SHA-256 verification before serving payload.
			if cfg.ExpectedSHA256 != nil {
				expectedHex, payload, err := cfg.ExpectedSHA256(r)
				if err != nil {
					http.Error(w, "dossier lookup failed", http.StatusBadGateway)
					return
				}
				sum := sha256.Sum256(payload)
				if !strings.EqualFold(hex.EncodeToString(sum[:]), expectedHex) {
					http.Error(w, "sha256 mismatch", http.StatusUnprocessableEntity)
					return
				}
			}

			next.ServeHTTP(w, r)
		})
	}
}
