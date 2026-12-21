package idox_cdp

import (
	"chain"
	"testing"

	"gno.land/p/nt/testutils/v0"
	ixc_token "gno.land/r/edwin/ixc_token"
)

func TestPhase2NativeUgnotPoolCredit(cur realm, t *testing.T) {
	lp := testutils.TestAddress("native_lp")
	borrower := testutils.TestAddress("dual_borrower")
	realmAddr := chain.PackageAddress("gno.land/r/edwin/idox_cdp")

	// Seed realm bank balance to simulate attached tx send-envelopes
	testing.IssueCoins(realmAddr, chain.NewCoins(chain.NewCoin("ugnot", 200_000_000)))

	// 1. LP seeds 100 GNOT into the native credit pool
	testing.SetOriginCaller(lp)
	testing.SetRealm(testing.NewUserRealm(lp))
	testing.SetOriginSend(chain.NewCoins(chain.NewCoin("ugnot", 100_000_000)))
	DepositPoolLiquidity(cross(cur), 100_000_000)
	if avail := AvailablePoolLiquidity(); avail != 100_000_000 {
		t.Fatalf("expected 100M available liquidity, got %d", avail)
	}

	// Authorize idox_cdp on ixc_token
	testing.SetRealm(testing.NewCodeRealm(GovDAOPath))
	ixc_token.GovSetCDPRealm(cross(cur), "gno.land/r/edwin/idox_cdp")

	// 2. Borrower locks $100 full-range LP NFT, borrows $25 IXC + $25 native ugnot (combined CR = 200%)
	testing.SetRealm(testing.NewCodeRealm("gno.land/r/edwin/idox_cdp"))
	testing.SetOriginCaller(borrower)
	testing.SetRealm(testing.NewUserRealm(borrower))
	testing.SetOriginSend(chain.Coins{})
	vid := DepositFullRangeLP(cross(cur), "GNS/wugnot", 201, FullRangeMinTik, FullRangeMaxTik, 100_000_000)
	BorrowIXC(cross(cur), vid, 25_000_000)
	BorrowNativeUgnot(cross(cur), vid, 25_000_000)

	// Borrowing another $20 ugnot pushes combined debt to $70 (CR = 142% < 165%) -> must panic
	if revive(func() { BorrowNativeUgnot(cross(cur), vid, 20_000_000) }) == nil {
		t.Fatal("expected panic on combined IXC + ugnot LTV breach")
	}

	// 3. Repay $25 native ugnot -> restores full 100M pool liquidity
	testing.SetOriginSend(chain.NewCoins(chain.NewCoin("ugnot", 125_000_000)))
	RepayNativeUgnot(cross(cur), vid, 25_000_000)
	if avail := AvailablePoolLiquidity(); avail != 100_000_000 {
		t.Fatalf("expected 100M available after repay, got %d", avail)
	}

	// 4. LP withdraws 40M ugnot cleanly
	testing.SetOriginCaller(lp)
	testing.SetRealm(testing.NewUserRealm(lp))
	testing.SetOriginSend(chain.Coins{})
	WithdrawPoolLiquidity(cross(cur), 40_000_000)
	if avail := AvailablePoolLiquidity(); avail != 60_000_000 {
		t.Fatalf("expected 60M available after withdraw, got %d", avail)
	}
}
