package cov_token

import (
	"crypto/sha256"
	"encoding/hex"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/ufmt/v0"
	"gno.land/r/edwin/idox_token"
)

func TestCov7MCapAndAsymptoticDecay(cur realm, t *testing.T) {
	if RemainingCovSupply() != MaxCovSupply {
		t.Fatalf("expected 7,000,000 COV headroom, got %d", RemainingCovSupply())
	}

	q1 := QuoteBurnCov(7_000_000_000_000)
	if q1 != 3_500_000_000_000 {
		t.Fatalf("expected 3,500,000 COV quote at K=7M ATONE, got %d", q1)
	}

	testing.SetRealm(testing.NewCodeRealm("gno.land/r/gov/dao"))
	idox_token.GovSetCovRealm(cross(cur), "gno.land/r/edwin/cov_token")

	GovSetMintGuardrails(cross(cur), 5_000_000_000_000, 7_000_000_000_000, false)
	burner := testutils.TestAddress("burner")
	testing.SetRealm(testing.NewUserRealm(govAddr))
	RecordAtoneBurn(cross(cur), "TX_DECAY_001", burner, 7_000_000_000_000, 0)

	expectedInitiator := q1 - (q1*2)/3
	if BalanceOf(burner) != expectedInitiator {
		t.Fatalf("burner got %d, want %d", BalanceOf(burner), expectedInitiator)
	}

	q2 := QuoteBurnCov(7_000_000_000_000)
	if q2 != 1_750_000_000_000 {
		t.Fatalf("expected decayed quote 1,750,000 COV on second 7M burn, got %d", q2)
	}
}

func TestCovGenesisAndBonusDrops(cur realm, t *testing.T) {
	claimer := testutils.TestAddress("claimer")
	leaf := sha256.Sum256([]byte(ufmt.Sprintf("%s:%d", claimer.String(), OneCovUnit)))
	rootHex := hex.EncodeToString(leaf[:])

	testing.SetRealm(testing.NewUserRealm(govAddr))
	GovSetGenesisDrop(cross(cur), rootHex, 100)

	testing.SetRealm(testing.NewUserRealm(claimer))
	ClaimGenesisCov(cross(cur), OneCovUnit, "")
	if BalanceOf(claimer) != OneCovUnit {
		t.Fatalf("claimer balance = %d, want %d", BalanceOf(claimer), OneCovUnit)
	}
}
