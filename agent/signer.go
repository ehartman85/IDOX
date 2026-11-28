package main

import (
	"bytes"
	"context"
	"fmt"
	"os/exec"
	"strconv"
	"strings"
)

type TxResult struct {
	TxHash  string
	Height  string
	GasUsed string
	RawOut  string
}

// TxBroadcaster abstracts signing so gnokey can be swapped for native gnoclient later.
type TxBroadcaster interface {
	AuditAndRelease(ctx context.Context, vaultID uint64, milestoneID int, auditNote string) (*TxResult, error)
}

type GnokeyBroadcaster struct {
	KeyName   string
	Password  string
	PkgPath   string
	ChainID   string
	Remote    string
	GasFee    string
	GasWanted string
}

func (g *GnokeyBroadcaster) AuditAndRelease(
	ctx context.Context,
	vaultID uint64,
	milestoneID int,
	auditNote string,
) (*TxResult, error) {
	args := []string{
		"maketx", "call",
		"-pkgpath", g.PkgPath,
		"-func", "AIAuditAndRelease",
		"-args", strconv.FormatUint(vaultID, 10),
		"-args", strconv.Itoa(milestoneID),
		"-args", auditNote,
		"-gas-fee", g.GasFee,
		"-gas-wanted", g.GasWanted,
		"-broadcast",
		"-chainid", g.ChainID,
		"-remote", g.Remote,
		"-insecure-password-stdin",
		g.KeyName,
	}

	cmd := exec.CommandContext(ctx, "gnokey", args...)
	cmd.Stdin = strings.NewReader(g.Password + "\n")

	var out bytes.Buffer
	cmd.Stdout = &out
	cmd.Stderr = &out

	err := cmd.Run()
	raw := out.String()
	if err != nil {
		return nil, fmt.Errorf("gnokey broadcast failed: %w\n%s", err, strings.TrimSpace(raw))
	}

	res := &TxResult{RawOut: raw}
	for _, line := range strings.Split(raw, "\n") {
		line = strings.TrimSpace(line)
		switch {
		case strings.HasPrefix(line, "TX HASH:"):
			res.TxHash = strings.TrimSpace(strings.TrimPrefix(line, "TX HASH:"))
		case strings.HasPrefix(line, "HEIGHT:"):
			res.Height = strings.TrimSpace(strings.TrimPrefix(line, "HEIGHT:"))
		case strings.HasPrefix(line, "GAS USED:"):
			res.GasUsed = strings.TrimSpace(strings.TrimPrefix(line, "GAS USED:"))
		}
	}
	if res.TxHash == "" {
		return nil, fmt.Errorf("no TX HASH returned:\n%s", strings.TrimSpace(raw))
	}
	return res, nil
}
