package ixc_token

import (
	"testing"

	"gno.land/p/nt/testutils/v0"
)

func TestIXCMintBurnAuth(cur realm, t *testing.T) {
	borrower := testutils.TestAddress("borrower")
	attacker := testutils.TestAddress("attacker")

	testing.SetRealm(testing.NewCodeRealm(GovDAOPath))
	GovSetCDPRealm(cross(cur), "gno.land/r/edwin/idox_cdp")

	// Unauthorized mint must panic
	testing.SetRealm(testing.NewUserRealm(attacker))
	if revive(func() { Mint(cross(cur), attacker, 1_000_000) }) == nil {
		t.Fatal("expected panic on unauthorized mint")
	}

	// Authorized CDP mint & burn
	testing.SetRealm(testing.NewCodeRealm("gno.land/r/edwin/idox_cdp"))
	Mint(cross(cur), borrower, 50_000_000)
	if got := BalanceOf(borrower); got != 50_000_000 {
		t.Fatalf("expected 50_000_000, got %d", got)
	}
	Burn(cross(cur), borrower, 20_000_000)
	if got := TotalSupply(); got != 30_000_000 {
		t.Fatalf("expected supply 30_000_000, got %d", got)
	}
}
