package main

import (
	"bytes"
	"encoding/base64"
	"encoding/json"
	"flag"
	"log"
	"net/http"
	"time"

	"idox-x402-gateway/middleware"

	gnoexact "github.com/gnolang/x402/server/exact"
	x402 "github.com/x402-foundation/x402/go/v2"
	x402http "github.com/x402-foundation/x402/go/v2/http"
	nethttpmw "github.com/x402-foundation/x402/go/v2/http/nethttp"
)

func queryOnyx(rpcURL, pkg, route string) (string, error) {
	q := base64.StdEncoding.EncodeToString([]byte(pkg + ":" + route))
	body, _ := json.Marshal(map[string]any{
		"jsonrpc": "2.0", "id": 1, "method": "abci_query",
		"params": map[string]string{"path": "vm/qrender", "data": q},
	})
	resp, err := (&http.Client{Timeout: 10 * time.Second}).Post(rpcURL, "application/json", bytes.NewReader(body))
	if err != nil {
		return "", err
	}
	defer resp.Body.Close()
	var out struct {
		Result struct{ Response struct{ ResponseBase struct{ Data string } } }
	}
	_ = json.NewDecoder(resp.Body).Decode(&out)
	raw, err := base64.StdEncoding.DecodeString(out.Result.Response.ResponseBase.Data)
	return string(raw), err
}

func main() {
	addr := flag.String("addr", ":8402", "listen address")
	payTo := flag.String("pay-to", "g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne", "GNO recipient address")
	facURL := flag.String("facilitator", "https://facilitator.onyx.testnets.gno.land", "x402 facilitator URL")
	rpcURL := flag.String("rpc", "https://rpc.onyx.testnets.gno.land:443", "Onyx RPC URL")
	pkg := flag.String("pkg", "gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/idox", "Idox realm path")
	credsPkg := flag.String("creds-pkg", "gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/idox_creds", "idox_creds realm path")
	credType := flag.String("cred-type", "MASTER_ELEC", "required soulbound credential type")
	jurisdiction := flag.String("jurisdiction", "FL", "required credential jurisdiction")
	flag.Parse()

	mux := http.NewServeMux()
	mux.HandleFunc("GET /dossier", func(w http.ResponseWriter, r *http.Request) {
		route := r.URL.Query().Get("route")
		if route == "" {
			route = "agent/pending"
		}
		data, err := queryOnyx(*rpcURL, *pkg, route)
		if err != nil {
			http.Error(w, err.Error(), http.StatusBadGateway)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		_ = json.NewEncoder(w).Encode(map[string]any{"realm": *pkg, "route": route, "data": data})
	})

	routes := x402http.RoutesConfig{
		"GET /dossier": {
			Accepts: x402http.PaymentOptions{{
				Scheme: "exact", PayTo: *payTo,
				Price:   x402.AssetAmount{Asset: "ugnot", Amount: "100000"},
				Network: "gno:onyx-1",
			}},
			Description: "Idox soulbound-gated on-chain dossier (Onyx testnet)",
		},
	}

	creds := &middleware.GnoCredChecker{
		RPCURL:    *rpcURL,
		CredsPath: *credsPkg,
	}

	boundMux := middleware.PayerBindingGate(creds, *credType, *jurisdiction)(mux)

	x402Handler := nethttpmw.X402Payment(nethttpmw.Config{
		Routes:      routes,
		Facilitator: x402http.NewHTTPFacilitatorClient(&x402http.FacilitatorConfig{URL: *facURL}),
		Schemes:     []nethttpmw.SchemeConfig{{Network: "gno:onyx-1", Server: gnoexact.NewExactGnoScheme()}},
	})(boundMux)

	handler := middleware.SoulboundPreGate(creds, *credType, *jurisdiction)(x402Handler)

	log.Printf("idox-x402-gateway listening on %s (soulbound %s:%s + gno:onyx-1 -> %s)", *addr, *credType, *jurisdiction, *payTo)
	log.Fatal(http.ListenAndServe(*addr, handler))
}
