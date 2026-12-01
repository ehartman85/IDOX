package idox_pools

import (
	"chain"
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
)

func TestSelfFundedRemodelAndPCVTreasury(cur realm, t *testing.T) {
	homeowner := testutils.TestAddress("homeowner")
	contractor := testutils.TestAddress("remodel_gc")
	yieldRouter := testutils.TestAddress("float_router")
	poolAddr := chain.PackageAddress("gno.land/r/edwin/idox_pools")

	testing.IssueCoins(homeowner, chain.Coins{chain.NewCoin("ugnot", 100000)})
	testing.IssueCoins(yieldRouter, chain.Coins{chain.NewCoin("ugnot", 10000)})
	testing.IssueCoins(poolAddr, chain.Coins{chain.NewCoin("ugnot", 100000)})

	// 1. Homeowner self-funds a 50,000 ugnot kitchen remodel + 10% contingency (55,000 total)
	testing.SetOriginCaller(homeowner)
	testing.SetRealm(testing.NewUserRealm(homeowner))
	testing.SetOriginSend(chain.Coins{chain.NewCoin("ugnot", 55000)})
	poolID := CreateSelfFundedPool(
		cross(cur),
		"Kitchen Remodel Self-Funded",
		"US-FL-ALACHUA-09999",
		"ipfs://QmKitchenTerms",
		contractor,
		50000, 1000, 25000, 5,
		[]string{"Demo & Rough-In", "Cabinets & Finish"},
		[]string{"gc_license", "gc_license"},
		[]int64{25000, 25000},
	)

	// 2. Harvest 1,000 ugnot idle-float yield (20% protocol fee -> 200 ugnot; 80% client rebate -> 800 ugnot)
	testing.SetOriginCaller(yieldRouter)
	testing.SetRealm(testing.NewUserRealm(yieldRouter))
	testing.SetOriginSend(chain.Coins{chain.NewCoin("ugnot", 56000)})
	rebate, fee := RecordFloatYield(cross(cur), poolID, 1000, 2000)
	if rebate != 800 || fee != 200 {
		t.Fatalf("expected rebate=800 fee=200, got rebate=%d fee=%d", rebate, fee)
	}

	// Verify PCV split: 50% GNS (100), 30% Insurance (60), 20% Ops (40)
	if pcv.GNSStakingReserve != 100 || pcv.InsuranceReserve != 60 || pcv.OpsReserve != 40 {
		t.Fatalf("unexpected PCV split: GNS=%d Ins=%d Ops=%d", pcv.GNSStakingReserve, pcv.InsuranceReserve, pcv.OpsReserve)
	}

	// 3. Homeowner claims their 800 ugnot remodel rebate
	testing.SetOriginCaller(homeowner)
	testing.SetRealm(testing.NewUserRealm(homeowner))
	if claimed := ClaimClientRebate(cross(cur), poolID); claimed != 800 {
		t.Fatalf("expected claimed rebate 800, got %d", claimed)
	}

	out := RenderPCVTreasury()
	if !strings.Contains(out, "$GNS -> $xGNS Staking Reserve") || !strings.Contains(out, "100") {
		t.Fatalf("unexpected RenderPCVTreasury output:\n%s", out)
	}
}
