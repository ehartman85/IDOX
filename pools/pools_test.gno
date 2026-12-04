package idox_pools

import (
	"chain"
	"strconv"
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
)

func tryApproveChangeOrder(cur realm, poolID uint64, coID int, overage int64) bool {
	return revive(func() {
		ApproveChangeOrder(cross(cur), poolID, coID, overage)
	}) != nil
}

func TestContractPoolSeedingChangeOrdersAndWaterfall(cur realm, t *testing.T) {
	sponsor := testutils.TestAddress("sponsor")
	contractor := testutils.TestAddress("contractor")
	seniorLP := testutils.TestAddress("senior_lp")
	juniorLP := testutils.TestAddress("junior_lp")
	poolAddr := chain.PackageAddress("gno.land/r/edwin/idox_pools")

	testing.IssueCoins(seniorLP, chain.Coins{chain.NewCoin("ugnot", 100000)})
	testing.IssueCoins(juniorLP, chain.Coins{chain.NewCoin("ugnot", 50000)})
	testing.IssueCoins(sponsor, chain.Coins{chain.NewCoin("ugnot", 200000)})
	testing.IssueCoins(poolAddr, chain.Coins{chain.NewCoin("ugnot", 50000)})

	testing.SetOriginCaller(sponsor)
	testing.SetRealm(testing.NewUserRealm(sponsor))
	poolID := CreateContractPool(
		cross(cur),
		"Cedar Deck Repair",
		"US-FL-ALACHUA-01234",
		"ipfs://QmContractTermsV1",
		"deck_minor",
		contractor,
		10000, 1000, 8000, 3000, 800, 1500, 11000, 100, 6000, 5,
		[]string{"Demo & Framing", "Decking & Rails"},
		[]string{"gc_license", "gc_license"},
		[]int64{4000, 6000},
	)

	testing.SetOriginCaller(seniorLP)
	testing.SetRealm(testing.NewUserRealm(seniorLP))
	testing.SetOriginSend(chain.Coins{chain.NewCoin("ugnot", 8000)})
	SeedPool(cross(cur), poolID, TrancheSenior, 8000)

	testing.SetOriginCaller(juniorLP)
	testing.SetRealm(testing.NewUserRealm(juniorLP))
	testing.SetOriginSend(chain.Coins{chain.NewCoin("ugnot", 11000)})
	SeedPool(cross(cur), poolID, TrancheJunior, 3000)

	testing.SetOriginCaller(sponsor)
	testing.SetRealm(testing.NewUserRealm(sponsor))
	FinalizeSeeding(cross(cur), poolID)

	p := getPool(poolID)
	if p.Status != StatusActive {
		t.Fatalf("expected pool to be ACTIVE, got %d", p.Status)
	}

	testing.SetOriginCaller(contractor)
	testing.SetRealm(testing.NewUserRealm(contractor))
	co1 := RequestChangeOrder(cross(cur), poolID, "Replace rotted rim joist", "gc_license", 800, "ipfs://QmJoistProof")

	testing.SetOriginCaller(sponsor)
	testing.SetRealm(testing.NewUserRealm(sponsor))
	if ApproveChangeOrder(cross(cur), poolID, co1, 0) != 2 || p.ContingencyUsed != 800 {
		t.Fatalf("unexpected change order #1 state")
	}

	testing.SetOriginCaller(contractor)
	testing.SetRealm(testing.NewUserRealm(contractor))
	co2 := RequestChangeOrder(cross(cur), poolID, "Upgrade ledger flashing", "gc_license", 500, "ipfs://QmFlashProof")

	testing.SetOriginCaller(sponsor)
	testing.SetRealm(testing.NewUserRealm(sponsor))
	if !tryApproveChangeOrder(cur, poolID, co2, 0) {
		t.Fatalf("expected panic when change order exceeds contingency")
	}

	testing.SetOriginSend(chain.Coins{chain.NewCoin("ugnot", 11300)})
	if ApproveChangeOrder(cross(cur), poolID, co2, 300) != 3 || p.ContingencyUsed != 1000 {
		t.Fatalf("expected borrower-funded overage change order to succeed")
	}

	testing.SetOriginCaller(sponsor)
	testing.SetRealm(testing.NewUserRealm(sponsor))
	testing.SetOriginSend(chain.Coins{chain.NewCoin("ugnot", 23390)})
	RepayPool(cross(cur), poolID, 12090)

	testing.SetOriginCaller(seniorLP)
	testing.SetRealm(testing.NewUserRealm(seniorLP))
	if out := ClaimLenderReturn(cross(cur), poolID); out != 8640 {
		t.Fatalf("expected senior payout 8640, got %d", out)
	}

	testing.SetOriginCaller(juniorLP)
	testing.SetRealm(testing.NewUserRealm(juniorLP))
	if out := ClaimLenderReturn(cross(cur), poolID); out != 3450 {
		t.Fatalf("expected junior payout 3450, got %d", out)
	}

	// 6. Publish a Gnosh.ai advisory risk memo & verify Job Board, Deal Sheet, and Feed
	analyst := testutils.TestAddress("gnosh_analyst")
	testing.SetOriginCaller(analyst)
	testing.SetRealm(testing.NewUserRealm(analyst))
	PublishRiskMemo(cross(cur), poolID, "gnosh.ai/underwriter-v1", "A", 92, "GC verified; 10% contingency aligns with Alachua comps.", "ipfs://QmRiskMemoV1")

	idStr := strconv.FormatUint(poolID, 10)
	detail := Render("pool/" + idStr)
	if !strings.Contains(detail, "gnosh.ai/underwriter-v1") || !strings.Contains(detail, "92/100") {
		t.Fatalf("unexpected pool detail output:\n%s", detail)
	}
	feed := Render("board/feed")
	if !strings.Contains(feed, "POOL|" + idStr + "|CLOSED|deck_minor|US-FL-ALACHUA-01234") {
		t.Fatalf("unexpected board/feed output:\n%s", feed)
	}

	rendered := Render("")
	if !strings.Contains(rendered, "Cedar Deck Repair") || !strings.Contains(rendered, "CLOSED") {
		t.Fatalf("unexpected Render output:\n%s", rendered)
	}
}

func TestMultiVerticalEquipmentCreditAndIdoxPerks(cur realm, t *testing.T) {
	borrower := testutils.TestAddress("fleet_borrower")
	operator := testutils.TestAddress("dot_carrier")

	testing.SetOriginCaller(borrower)
	testing.SetRealm(testing.NewUserRealm(borrower))
	facilityID := CreateCreditFacility(
		cross(cur),
		"Refrigerated Fleet Expansion (3 Units)",
		"VIN-1HTMMAAM74H654321",
		"ipfs://QmFleetFacilityTerms",
		"equipment_fleet",
		operator,
		60000, 1000, 50000, 16000, 750, 1400, 66000, 100, 30000, 5,
		[]string{"Chassis Delivery & VIN Inspection", "Reefer Upfit & DOT Certification"},
		[]string{"dot_carrier", "epa_certified"},
		[]int64{30000, 30000},
	)

	// Operator bonds 500 IDOX (500_000_000 uidox) -> drops cash retainage from 10% (1000 bps) to 2% (200 bps)
	testing.SetOriginCaller(operator)
	testing.SetRealm(testing.NewUserRealm(operator))
	ApplyIdoxOperatorBond(cross(cur), facilityID, 500_000_000, 200)

	// Borrower burns 100 IDOX (100_000_000 uidox) -> unlocks 35 bps origination/draw fee rebate
	testing.SetOriginCaller(borrower)
	testing.SetRealm(testing.NewUserRealm(borrower))
	ApplyIdoxFeeRebate(cross(cur), facilityID, 100_000_000, 35)

	detail := Render("pool/" + strconv.FormatUint(facilityID, 10))
	if !strings.Contains(detail, "equipment_fleet") || !strings.Contains(detail, "VIN-1HTMMAAM74H654321") || !strings.Contains(detail, "Retainage 2.00%") {
		t.Fatalf("unexpected multi-vertical facility detail:\n%s", detail)
	}
}
