package middleware

import (
	"bytes"
	"encoding/base64"
	"encoding/json"
	"fmt"
	"net/http"
	"regexp"
	"strings"
	"time"
)

var safeArgRe = regexp.MustCompile(`^[A-Za-z0-9_-]+$`)

// GnoCredChecker queries idox_creds.HasActiveCredential via Tendermint2 abci_query (vm/qeval).
type GnoCredChecker struct {
	RPCURL    string
	CredsPath string // e.g. gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/idox_creds
	Client    *http.Client
}

func (g *GnoCredChecker) HasActiveCredential(owner, credType, jurisdiction string) (bool, error) {
	if !safeArgRe.MatchString(owner) || !safeArgRe.MatchString(credType) || (jurisdiction != "" && !safeArgRe.MatchString(jurisdiction)) {
		return false, nil
	}
	expr := fmt.Sprintf("%s.HasActiveCredential(%q, %q, %q)", g.CredsPath, owner, credType, jurisdiction)
	body, err := json.Marshal(map[string]any{
		"jsonrpc": "2.0",
		"id":      1,
		"method":  "abci_query",
		"params": map[string]string{
			"path": "vm/qeval",
			"data": base64.StdEncoding.EncodeToString([]byte(expr)),
		},
	})
	if err != nil {
		return false, err
	}

	httpClient := g.Client
	if httpClient == nil {
		httpClient = &http.Client{Timeout: 10 * time.Second}
	}
	resp, err := httpClient.Post(g.RPCURL, "application/json", bytes.NewReader(body))
	if err != nil {
		return false, err
	}
	defer resp.Body.Close()

	var out struct {
		Result struct {
			Response struct {
				ResponseBase struct {
					Error any    `json:"Error"`
					Data  string `json:"Data"`
				} `json:"ResponseBase"`
			} `json:"response"`
		} `json:"result"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&out); err != nil {
		return false, err
	}
	if out.Result.Response.ResponseBase.Error != nil {
		return false, fmt.Errorf("abci_query error: %v", out.Result.Response.ResponseBase.Error)
	}
	raw, err := base64.StdEncoding.DecodeString(out.Result.Response.ResponseBase.Data)
	if err != nil {
		return false, err
	}
	return strings.Contains(string(raw), "(true bool)"), nil
}

// SoulboundPreGate enforces an active idox_creds badge before delegating to nethttpmw.X402Payment.
func SoulboundPreGate(creds CredChecker, credType, jurisdiction string) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			caller := strings.TrimSpace(r.Header.Get("X-Caller-Address"))
			if caller == "" {
				http.Error(w, "missing X-Caller-Address header", http.StatusBadRequest)
				return
			}
			ok, err := creds.HasActiveCredential(caller, credType, jurisdiction)
			if err != nil {
				http.Error(w, "credential check failed: "+err.Error(), http.StatusBadGateway)
				return
			}
			if !ok {
				http.Error(w, "missing or revoked soulbound credential", http.StatusForbidden)
				return
			}
			next.ServeHTTP(w, r)
		})
	}
}
