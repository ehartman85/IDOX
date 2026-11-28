package main

import (
	"context"
	"fmt"
	"net/http"
	"strings"
	"time"
)

type AuditDecision struct {
	Approved  bool
	Reason    string
	AuditNote string
}

// ProofAuditor can be swapped for an LLM vision/document verifier later.
type ProofAuditor interface {
	Audit(ctx context.Context, item SubmittedItem) (AuditDecision, error)
}

// CheckGuardrails mirrors on-chain guardrails locally to avoid burning gas on reverts.
func CheckGuardrails(snap *AgentSnapshot, item SubmittedItem) (bool, string) {
	p := snap.Policy
	if p.Paused {
		return false, "circuit breaker is PAUSED"
	}
	if p.LastApprovedBlock > 0 && p.CooldownBlocks > 0 {
		elapsed := snap.ChainHeight - p.LastApprovedBlock
		if elapsed < p.CooldownBlocks {
			return false, fmt.Sprintf("cooldown active (%d/%d blocks elapsed)", elapsed, p.CooldownBlocks)
		}
	}
	if item.Allocation > p.MaxSinglePayout {
		return false, fmt.Sprintf("allocation %d exceeds MaxSinglePayout %d", item.Allocation, p.MaxSinglePayout)
	}
	if p.DailySpent+item.Allocation > p.DailySpendLimit {
		return false, fmt.Sprintf("daily cap breach (%d + %d > %d)", p.DailySpent, item.Allocation, p.DailySpendLimit)
	}
	if p.RequireBadgeMatch && item.RequiredBadge != "" && !item.HasBadge {
		return false, fmt.Sprintf("contractor missing required badge %q", item.RequiredBadge)
	}
	return true, ""
}

type RuleBasedAuditor struct {
	VerifyIPFS  bool
	IPFSGateway string
	HTTP        *http.Client
}

func NewRuleBasedAuditor(verifyIPFS bool) *RuleBasedAuditor {
	return &RuleBasedAuditor{
		VerifyIPFS:  verifyIPFS,
		IPFSGateway: "https://ipfs.io/ipfs/",
		HTTP:        &http.Client{Timeout: 8 * time.Second},
	}
}

func (a *RuleBasedAuditor) Audit(ctx context.Context, item SubmittedItem) (AuditDecision, error) {
	if !strings.HasPrefix(item.ProofHash, "ipfs://") {
		return AuditDecision{Approved: false, Reason: "proof must use ipfs:// URI scheme"}, nil
	}
	cid := strings.TrimPrefix(item.ProofHash, "ipfs://")
	if len(cid) < 12 || (!strings.HasPrefix(cid, "Qm") && !strings.HasPrefix(cid, "bafy")) {
		return AuditDecision{Approved: false, Reason: "invalid IPFS CID format"}, nil
	}

	if a.VerifyIPFS {
		req, err := http.NewRequestWithContext(ctx, http.MethodHead, a.IPFSGateway+cid, nil)
		if err != nil {
			return AuditDecision{}, err
		}
		resp, err := a.HTTP.Do(req)
		if err != nil {
			return AuditDecision{Approved: false, Reason: fmt.Sprintf("IPFS gateway unreachable: %v", err)}, nil
		}
		resp.Body.Close()
		if resp.StatusCode >= 400 {
			return AuditDecision{Approved: false, Reason: fmt.Sprintf("IPFS proof returned HTTP %d", resp.StatusCode)}, nil
		}
	}

	badgeNote := "no badge required"
	if item.RequiredBadge != "" {
		badgeNote = "verified badge " + item.RequiredBadge
	}
	return AuditDecision{
		Approved:  true,
		AuditNote: fmt.Sprintf("Auto-audited proof %s (%s)", item.ProofHash, badgeNote),
	}, nil
}
