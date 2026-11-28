package main

import (
	"context"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"strconv"
	"strings"
	"time"
)

type PolicyState struct {
	Paused            bool
	AgentAddr         string
	MaxSinglePayout   int64
	DailySpendLimit   int64
	DailySpent        int64
	CooldownBlocks    int64
	RequireBadgeMatch bool
	LastApprovedBlock int64
}

type SubmittedItem struct {
	VaultID       uint64
	MilestoneID   int
	Contractor    string
	RequiredBadge string
	HasBadge      bool
	Allocation    int64
	ProofHash     string
	Title         string
}

type AgentSnapshot struct {
	ChainHeight int64
	Policy      PolicyState
	Items       []SubmittedItem
}

type RPCClient struct {
	BaseURL string
	HTTP    *http.Client
}

func NewRPCClient(baseURL string) *RPCClient {
	return &RPCClient{
		BaseURL: strings.TrimRight(baseURL, "/"),
		HTTP:    &http.Client{Timeout: 10 * time.Second},
	}
}

func (c *RPCClient) LatestHeight(ctx context.Context) (int64, error) {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, c.BaseURL+"/status", nil)
	if err != nil {
		return 0, err
	}
	resp, err := c.HTTP.Do(req)
	if err != nil {
		return 0, err
	}
	defer resp.Body.Close()

	var payload struct {
		Result struct {
			SyncInfo struct {
				LatestBlockHeight string `json:"latest_block_height"`
			} `json:"sync_info"`
		} `json:"result"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&payload); err != nil {
		return 0, fmt.Errorf("decode /status: %w", err)
	}
	return strconv.ParseInt(payload.Result.SyncInfo.LatestBlockHeight, 10, 64)
}

func (c *RPCClient) QueryRender(ctx context.Context, renderPath string) (string, error) {
	q := url.Values{}
	q.Set("path", `"vm/qrender"`)
	q.Set("data", "0x"+hex.EncodeToString([]byte(renderPath)))

	req, err := http.NewRequestWithContext(ctx, http.MethodGet, c.BaseURL+"/abci_query?"+q.Encode(), nil)
	if err != nil {
		return "", err
	}
	resp, err := c.HTTP.Do(req)
	if err != nil {
		return "", err
	}
	defer resp.Body.Close()

	body, err := io.ReadAll(resp.Body)
	if err != nil {
		return "", err
	}

	var payload struct {
		Result struct {
			Response struct {
				ResponseBase struct {
					Error json.RawMessage `json:"Error"`
					Data  string          `json:"Data"`
					Log   string          `json:"Log"`
				} `json:"ResponseBase"`
			} `json:"response"`
		} `json:"result"`
	}
	if err := json.Unmarshal(body, &payload); err != nil {
		return "", fmt.Errorf("decode abci_query: %w", err)
	}

	rb := payload.Result.Response.ResponseBase
	if len(rb.Error) > 0 && string(rb.Error) != "null" {
		return "", fmt.Errorf("abci error: %s (%s)", string(rb.Error), rb.Log)
	}
	raw, err := base64.StdEncoding.DecodeString(rb.Data)
	if err != nil {
		return "", fmt.Errorf("decode base64 ResponseBase.Data: %w", err)
	}
	return string(raw), nil
}

func (c *RPCClient) FetchSnapshot(ctx context.Context, pkgPath string) (*AgentSnapshot, error) {
	height, err := c.LatestHeight(ctx)
	if err != nil {
		return nil, err
	}
	feed, err := c.QueryRender(ctx, pkgPath+":agent/pending")
	if err != nil {
		return nil, err
	}
	snap, err := parseAgentFeed(feed)
	if err != nil {
		return nil, err
	}
	snap.ChainHeight = height
	return snap, nil
}

func parseAgentFeed(feed string) (*AgentSnapshot, error) {
	snap := &AgentSnapshot{}
	for _, line := range strings.Split(strings.TrimSpace(feed), "\n") {
		line = strings.TrimSpace(line)
		if line == "" {
			continue
		}
		parts := strings.Split(line, "|")
		switch parts[0] {
		case "POLICY":
			if len(parts) < 9 {
				return nil, fmt.Errorf("malformed POLICY line: %q", line)
			}
			snap.Policy.Paused = parts[1] == "true"
			snap.Policy.AgentAddr = parts[2]
			snap.Policy.MaxSinglePayout, _ = strconv.ParseInt(parts[3], 10, 64)
			snap.Policy.DailySpendLimit, _ = strconv.ParseInt(parts[4], 10, 64)
			snap.Policy.DailySpent, _ = strconv.ParseInt(parts[5], 10, 64)
			snap.Policy.CooldownBlocks, _ = strconv.ParseInt(parts[6], 10, 64)
			snap.Policy.RequireBadgeMatch = parts[7] == "true"
			snap.Policy.LastApprovedBlock, _ = strconv.ParseInt(parts[8], 10, 64)
		case "ITEM":
			if len(parts) < 9 {
				continue
			}
			vid, _ := strconv.ParseUint(parts[1], 10, 64)
			mid, _ := strconv.Atoi(parts[2])
			alloc, _ := strconv.ParseInt(parts[6], 10, 64)
			snap.Items = append(snap.Items, SubmittedItem{
				VaultID:       vid,
				MilestoneID:   mid,
				Contractor:    parts[3],
				RequiredBadge: parts[4],
				HasBadge:      parts[5] == "true",
				Allocation:    alloc,
				ProofHash:     parts[7],
				Title:         parts[8],
			})
		}
	}
	return snap, nil
}
