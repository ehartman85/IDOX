package idox_cdp

import (
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	ixc_token "gno.land/r/edwin/ixc_token"
)

func TestCDPLifecycleYieldAutoRepayAndLiquidation(cur realm, t *testing.T) {
	user := testutils.TestAddress("lp_borrower")
	liq := testutils.TestAddress("liquidator")

	// Authorize idox_cdp as the sole $IXC minter/burner via GovDAO
	testing.SetRealm(testing.NewCodeRealm(GovDAOPath))
	ixc_token.GovSetCDPRealm(cross(cur), "gno.land/r/edwin/idox_cdp")

	// 1. Narrow-range LP NFT must be rejected
	testing.SetRealm(testing.NewUserRealm(user))
	if revive(func() {
		DepositFullRangeLP(cross(cur), "GNS/wugnot", 101, -1000, 1000, 100_000_000)
	}) == nil {
		t.Fatal("expected panic for narrow-range LP NFT")
	}

	// 2. Deposit $100 full-range LP NFT and borrow $50 IXC -> real $IXC minted to user
	vid := DepositFullRangeLP(cross(cur), "GNS/wugnot", 102, FullRangeMinTik, FullRangeMaxTik, 100_000_000)
	BorrowIXC(cross(cur), vid, 50_000_000)
	if bal := ixc_token.BalanceOf(user); bal != 50_000_000 {
		t.Fatalf("expected 50M uixc minted to borrower, got %d", bal)
	}

	// 3. Repay $5 IXC -> burns $IXC from user ($45M debt, $45M balance)
	RepayIXC(cross(cur), vid, 5_000_000)
	if bal := ixc_token.BalanceOf(user); bal != 45_000_000 {
		t.Fatalf("expected 45M uixc after repay, got %d", bal)
	}

	// 4. Harvest $10 LP yield -> $5 auto-repays debt ($40M left), $5 -> PCV reserve
	repaid, toPCV := HarvestAndRouteYield(cross(cur), vid, 10_000_000)
	if repaid != 5_000_000 || toPCV != 5_000_000 {
		t.Fatalf("expected 5M/5M split, got %d/%d", repaid, toPCV)
	}
	if v := mustVault(vid); v.DebtPrincipal != 40_000_000 || pcvInsuranceRes != 5_000_000 {
		t.Fatalf("unexpected post-yield state: debt=%d pcv=%d", v.DebtPrincipal, pcvInsuranceRes)
	}

	// 5. Market crash: LP drops from $100 to $50 (CR = 125% < 130% liq threshold)
	testing.SetRealm(testing.NewCodeRealm(GovDAOPath))
	UpdateCollateralPrice(cross(cur), vid, 50_000_000)

	testing.SetRealm(testing.NewUserRealm(liq))
	seized, fee := LiquidateVault(cross(cur), vid)
	if fee != 500_000 || seized <= 40_000_000 {
		t.Fatalf("unexpected liquidation math: seized=%d fee=%d", seized, fee)
	}

	if !strings.Contains(Render(""), "Self-Repaying LP Vaults") {
		t.Fatal("unexpected Render() output")
	}
}

func TestCDPJSONRoutes(cur realm, t *testing.T) {
	if got := Render("json/cdp"); !strings.Contains(got, `"pcv_insurance_reserve":`) {
		t.Fatalf("unexpected json/cdp output: %s", got)
	}
	if got := Render("json/vaults"); !strings.Contains(got, `"vaults":[`) {
		t.Fatalf("unexpected json/vaults output: %s", got)
	}
	if got := Render("json/vault/1"); !strings.Contains(got, `"pool_pair":"GNS/wugnot"`) {
		t.Fatalf("unexpected json/vault/1 output: %s", got)
	}
	if got := Render("json/vault/999"); !strings.Contains(got, `"error":"vault not found"`) {
		t.Fatalf("expected not-found error, got: %s", got)
	}
}
