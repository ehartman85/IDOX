package middleware

import (
	"encoding/base64"
	"encoding/json"
	"errors"
	"net/http"
	"strings"

	"github.com/gnolang/gno/tm2/pkg/amino"
	_ "github.com/gnolang/gno/tm2/pkg/sdk/bank"
	"github.com/gnolang/gno/tm2/pkg/std"
)

// ExtractPayerFromPaymentSignature decodes a base64 x402 PAYMENT-SIGNATURE header
// and returns the verified Gno signer address (g1...).
func ExtractPayerFromPaymentSignature(headerVal string) (string, error) {
	headerVal = strings.TrimSpace(headerVal)
	if headerVal == "" {
		return "", errors.New("missing PAYMENT-SIGNATURE header")
	}

	raw, err := decodeBase64Flexible(headerVal)
	if err != nil {
		return "", errors.New("invalid base64 in PAYMENT-SIGNATURE")
	}

	var envelope struct {
		Payer   string          `json:"payer"`
		From    string          `json:"from"`
		Payload json.RawMessage `json:"payload"`
	}
	if err := json.Unmarshal(raw, &envelope); err != nil {
		return "", errors.New("invalid JSON in PAYMENT-SIGNATURE")
	}

	if addr := firstNonEmpty(envelope.Payer, envelope.From); addr != "" {
		return addr, nil
	}

	if len(envelope.Payload) == 0 {
		return "", errors.New("empty payment payload")
	}

	var inner struct {
		Payer       string          `json:"payer"`
		From        string          `json:"from"`
		Transaction json.RawMessage `json:"transaction"`
		Tx          json.RawMessage `json:"tx"`
	}
	if err := json.Unmarshal(envelope.Payload, &inner); err == nil {
		if addr := firstNonEmpty(inner.Payer, inner.From); addr != "" {
			return addr, nil
		}
		txField := inner.Transaction
		if len(txField) == 0 {
			txField = inner.Tx
		}
		if len(txField) > 0 {
			if addr, err := extractSignerFromTxField(txField); err == nil && addr != "" {
				return addr, nil
			}
		}
	}

	return "", errors.New("could not extract payer address from PAYMENT-SIGNATURE")
}

func extractSignerFromTxField(field json.RawMessage) (string, error) {
	// Case 1: field is a JSON string (base64-encoded Amino or JSON std.Tx)
	var encoded string
	if err := json.Unmarshal(field, &encoded); err == nil && encoded != "" {
		bz, err := decodeBase64Flexible(encoded)
		if err != nil {
			bz = []byte(encoded)
		}
		return signerFromTxBytes(bz)
	}
	// Case 2: field is an inline JSON std.Tx object
	return signerFromTxBytes(field)
}

func signerFromTxBytes(bz []byte) (string, error) {
	var tx std.Tx
	if err := amino.Unmarshal(bz, &tx); err != nil {
		if err2 := amino.UnmarshalJSON(bz, &tx); err2 != nil {
			return "", err
		}
	}
	if len(tx.Signatures) == 0 || tx.Signatures[0].PubKey == nil {
		return "", errors.New("transaction missing signature pubkey")
	}
	return tx.Signatures[0].PubKey.Address().String(), nil
}

func decodeBase64Flexible(s string) ([]byte, error) {
	if b, err := base64.StdEncoding.DecodeString(s); err == nil {
		return b, nil
	}
	if b, err := base64.RawStdEncoding.DecodeString(s); err == nil {
		return b, nil
	}
	if b, err := base64.URLEncoding.DecodeString(s); err == nil {
		return b, nil
	}
	return base64.RawURLEncoding.DecodeString(s)
}

func firstNonEmpty(vals ...string) string {
	for _, v := range vals {
		if s := strings.TrimSpace(v); s != "" {
			return s
		}
	}
	return ""
}

// PayerBindingGate runs INSIDE nethttpmw.X402Payment to guarantee that the
// wallet that signed the x402 payment matches X-Caller-Address and holds the
// required Soulbound badge (blocking header-spoofing attacks).
func PayerBindingGate(creds CredChecker, credType, jurisdiction string) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			claimed := strings.TrimSpace(r.Header.Get("X-Caller-Address"))
			sigHeader := r.Header.Get("PAYMENT-SIGNATURE")
			if sigHeader == "" {
				sigHeader = r.Header.Get("X-PAYMENT")
			}

			payer, err := ExtractPayerFromPaymentSignature(sigHeader)
			if err != nil {
				http.Error(w, "payer binding failed: "+err.Error(), http.StatusForbidden)
				return
			}
			if !strings.EqualFold(claimed, payer) {
				http.Error(w, "payer address does not match X-Caller-Address", http.StatusForbidden)
				return
			}

			ok, err := creds.HasActiveCredential(payer, credType, jurisdiction)
			if err != nil {
				http.Error(w, "credential check failed: "+err.Error(), http.StatusBadGateway)
				return
			}
			if !ok {
				http.Error(w, "payer lacks active soulbound credential", http.StatusForbidden)
				return
			}

			next.ServeHTTP(w, r)
		})
	}
}
