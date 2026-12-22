package idox_cdp

import (
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	ixc_token "gno.land/r/edwin/ixc_token"
)

type mockOracle struct {
	pricePerUnit int64 // collateral value returned per 1_000_000 liquidity
}

func (m *mockOracle) ValueFullRangeLP(_ string, liquidity int64) (int64, error) {
	return (liquidity * m.pricePerUnit) / 1_000_000, nil
}

func TestSoloImmutableCDPLifecycle(cur realm, t *testing.T) {
	user := testutils.TestAddress("lp_owner")
	liq := testutils.TestAddress("liquidator")

	// Authorize idox_cdp on ixc_token & lock TWAP oracle permanently
	testing.SetRealm(testing.NewCodeRealm(GovDAOPath))
	ixc_token.GovSetCDPRealm(cross(cur), "gno.land/r/edwin/idox_cdp")

	oracle := &mockOracle{pricePerUnit: 1_000_000} // 1:1 -> 100M liq = 100M collateral value
	LockAdapters(cross(cur), nil, oracle)

	// Re-locking adapters must panic
	if revive(func() { LockAdapters(cross(cur), nil, oracle) }) == nil {
		t.Fatal("expected panic on second LockAdapters call")
	}

	// 1. Narrow-range LP NFT rejected
	testing.SetRealm(testing.NewUserRealm(user))
	if revive(func() {
		DepositFullRangeLP(cross(cur), "GNS/wugnot", 101, 100_000_000, -1000, 1000)
	}) == nil {
		t.Fatal("expected panic on narrow-range LP NFT")
	}

	// 2. Deposit full-range LP & mint 50 IXC (200% CR >= 165%)
	vid := DepositFullRangeLP(cross(cur), "GNS/wugnot", 102, 100_000_000, FullRangeMinTick, FullRangeMaxTick)
	BorrowIXC(cross(cur), vid, 50_000_000)
	if got := ixc_token.BalanceOf(user); got != 50_000_000 {
		t.Fatalf("expected 50M IXC minted, got %d", got)
	}

	// Minting +20 IXC breaches 165% MinCR -> must panic
	if revive(func() { BorrowIXC(cross(cur), vid, 20_000_000) }) == nil {
		t.Fatal("expected panic on MinCR breach")
	}

	// 3. Harvest 10M yield -> 8.5M auto-repay (debt=41.5M), 1.5M internal badDebtBuffer
	repaid, toBuf := HarvestAndRepay(cross(cur), vid, 10_000_000)
	if repaid != 8_500_000 || toBuf != 1_500_000 {
		t.Fatalf("expected 8.5M/1.5M split, got %d/%d", repaid, toBuf)
	}

	// 4. GovDAO pauses NEW minting -> BorrowIXC blocked, but RepayIXC still works
	testing.SetRealm(testing.NewCodeRealm(GovDAOPath))
	GovDAOPauseNewMinting(cross(cur), true)

	testing.SetRealm(testing.NewUserRealm(user))
	if revive(func() { BorrowIXC(cross(cur), vid, 1_000_000) }) == nil {
		t.Fatal("expected panic when new minting is paused")
	}
	RepayIXC(cross(cur), vid, 1_500_000) // debt now 40_000_000
	if v := mustVault(vid); v.DebtPrincipal != 40_000_000 {
		t.Fatalf("expected 40M debt after repay, got %d", v.DebtPrincipal)
	}

	// 5. TWAP drops 50% (collateral=50M vs 40M debt -> 125% CR < 130% LiqCR) -> liquidatable
	oracle.pricePerUnit = 500_000
	testing.SetRealm(testing.NewUserRealm(liq))
	seized, fee := LiquidateVault(cross(cur), vid)
	if fee != 500_000 || seized != 42_400_000 {
		t.Fatalf("unexpected liquidation math: seized=%d fee=%d", seized, fee)
	}
	if badDebtBuffer != 3_900_000 {
		t.Fatalf("expected badDebtBuffer=3.9M, got %d", badDebtBuffer)
	}

	// 6. Unpause & verify full mint -> repay -> CloseVault path
	testing.SetRealm(testing.NewCodeRealm(GovDAOPath))
	GovDAOPauseNewMinting(cross(cur), false)
	oracle.pricePerUnit = 1_000_000

	testing.SetRealm(testing.NewUserRealm(user))
	vid2 := DepositFullRangeLP(cross(cur), "GNS/wugnot", 103, 50_000_000, FullRangeMinTick, FullRangeMaxTick)
	BorrowIXC(cross(cur), vid2, 10_000_000)
	RepayIXC(cross(cur), vid2, 10_000_000)
	CloseVault(cross(cur), vid2)
	if !mustVault(vid2).Closed {
		t.Fatal("expected vault #2 to be closed")
	}

	if !strings.Contains(Render("json/cdp"), `"bad_debt_buffer":3900000`) {
		t.Fatalf("unexpected json/cdp: %s", Render("json/cdp"))
	}
}
