package main

import (
	"context"
	"flag"
	"fmt"
	"log"
	"os"
	"os/signal"
	"strings"
	"syscall"
	"time"
)

func main() {
	rpcURL := flag.String("rpc", "http://127.0.0.1:26657", "Gno.land Tendermint2 RPC URL")
	pkgPath := flag.String("pkg", "gno.land/r/edwin/idox", "Idox realm package path")
	keyName := flag.String("key", "devadmin", "gnokey local key name for AI agent")
	chainID := flag.String("chainid", "dev", "chain ID")
	gasFee := flag.String("gas-fee", "1000000ugnot", "gas fee")
	gasWanted := flag.String("gas-wanted", "20000000", "gas wanted")
	interval := flag.Duration("interval", 3*time.Second, "poll interval")
	dryRun := flag.Bool("dry-run", false, "evaluate guardrails and proofs without broadcasting")
	verifyIPFS := flag.Bool("verify-ipfs", false, "perform HTTP HEAD check on ipfs.io gateway (rule mode)")
	auditorMode := flag.String("auditor", "rule", "auditor backend: rule | llm")
	llmURL := flag.String("llm-url", "https://api.openai.com/v1/chat/completions", "OpenAI-compatible chat completions endpoint")
	llmModel := flag.String("llm-model", "gpt-4o-mini", "LLM/vision model name")
	ipfsGateway := flag.String("ipfs-gateway", "https://ipfs.io/ipfs/", "IPFS HTTP gateway base URL")
	minConfidence := flag.Float64("min-confidence", 0.80, "minimum LLM approval confidence (0.0-1.0)")
	verbose := flag.Bool("verbose", false, "log poll heartbeats and full broadcast output")
	once := flag.Bool("once", false, "run a single poll cycle and exit")
	flag.Parse()

	remoteHost := strings.TrimPrefix(strings.TrimPrefix(*rpcURL, "http://"), "https://")
	rpc := NewRPCClient(*rpcURL)

	var auditor ProofAuditor
	switch strings.ToLower(*auditorMode) {
	case "llm":
		auditor = NewLLMAuditor(*llmURL, os.Getenv("LLM_API_KEY"), *llmModel, *ipfsGateway, *minConfidence)
	default:
		ra := NewRuleBasedAuditor(*verifyIPFS)
		ra.IPFSGateway = strings.TrimRight(*ipfsGateway, "/") + "/"
		auditor = ra
	}

	broadcaster := &GnokeyBroadcaster{
		KeyName:   *keyName,
		Password:  os.Getenv("GNOKEY_PASS"),
		PkgPath:   *pkgPath,
		ChainID:   *chainID,
		Remote:    remoteHost,
		GasFee:    *gasFee,
		GasWanted: *gasWanted,
	}

	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()

	log.Printf("Idox AI Auditor started | mode=%s rpc=%s pkg=%s key=%s gas-wanted=%s dry-run=%t",
		*auditorMode, *rpcURL, *pkgPath, *keyName, *gasWanted, *dryRun)

	lastStatus := map[string]string{}
	runCycle := func() {
		snap, err := rpc.FetchSnapshot(ctx, *pkgPath)
		if err != nil {
			log.Printf("[poll error] %v", err)
			return
		}

		if *verbose {
			log.Printf("[heartbeat] height=%d pending=%d paused=%t daily=%d/%d ugnot",
				snap.ChainHeight, len(snap.Items), snap.Policy.Paused, snap.Policy.DailySpent, snap.Policy.DailySpendLimit)
		}

		if len(snap.Items) == 0 {
			return
		}

		for _, item := range snap.Items {
			key := fmt.Sprintf("vault#%d/m#%d", item.VaultID, item.MilestoneID)

			if ok, reason := CheckGuardrails(snap, item); !ok {
				msg := "BLOCKED: " + reason
				if lastStatus[key] != msg {
					log.Printf("[%s] %s (%s)", key, msg, item.Title)
					lastStatus[key] = msg
				}
				continue
			}

			decision, err := auditor.Audit(ctx, item)
			if err != nil {
				log.Printf("[%s] audit error: %v", key, err)
				continue
			}
			if !decision.Approved {
				msg := "REJECTED: " + decision.Reason
				if lastStatus[key] != msg {
					log.Printf("[%s] %s", key, msg)
					lastStatus[key] = msg
				}
				continue
			}

			if *dryRun {
				log.Printf("[%s] DRY-RUN APPROVED -> %s", key, decision.AuditNote)
				continue
			}

			log.Printf("[%s] Guardrails passed -> broadcasting AIAuditAndRelease (%d ugnot)...", key, item.Allocation)
			res, err := broadcaster.AuditAndRelease(ctx, item.VaultID, item.MilestoneID, decision.AuditNote)
			if err != nil {
				summary := summarizeBroadcastErr(err)
				msg := "BROADCAST FAILED: " + summary
				if *verbose || lastStatus[key] != msg {
					log.Printf("[%s] %s", key, msg)
					if *verbose {
						log.Printf("[%s] raw error:\n%v", key, err)
					}
					lastStatus[key] = msg
				}
				continue
			}

			delete(lastStatus, key)
			log.Printf("[%s] RELEASED | height=%s gas=%s tx=%s", key, res.Height, res.GasUsed, res.TxHash)
			return
		}
	}

	runCycle()
	if *once {
		return
	}

	ticker := time.NewTicker(*interval)
	defer ticker.Stop()
	for {
		select {
		case <-ctx.Done():
			log.Println("Shutting down Idox AI Auditor.")
			return
		case <-ticker.C:
			runCycle()
		}
	}
}

func summarizeBroadcastErr(err error) string {
	var dataLine, gasUsed, gasWanted, infoLine, firstLine string
	for _, raw := range strings.Split(err.Error(), "\n") {
		line := strings.TrimSpace(raw)
		if line == "" {
			continue
		}
		if firstLine == "" {
			firstLine = line
		}
		switch {
		case strings.HasPrefix(line, "Data:"):
			dataLine = strings.TrimSpace(strings.TrimPrefix(line, "Data:"))
		case strings.HasPrefix(line, "GAS USED:"):
			gasUsed = strings.TrimSpace(strings.TrimPrefix(line, "GAS USED:"))
		case strings.HasPrefix(line, "GAS WANTED:"):
			gasWanted = strings.TrimSpace(strings.TrimPrefix(line, "GAS WANTED:"))
		case strings.HasPrefix(line, "INFO:"):
			if v := strings.TrimSpace(strings.TrimPrefix(line, "INFO:")); v != "" {
				infoLine = v
			}
		}
	}

	var details []string
	if gasUsed != "" || gasWanted != "" {
		details = append(details, fmt.Sprintf("gas %s/%s", gasUsed, gasWanted))
	}
	if infoLine != "" {
		details = append(details, infoLine)
	}

	base := dataLine
	if base == "" {
		base = firstLine
	}
	if len(details) > 0 {
		return fmt.Sprintf("%s (%s)", base, strings.Join(details, "; "))
	}
	return base
}
