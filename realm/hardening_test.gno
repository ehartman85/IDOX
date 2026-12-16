package idox

import (
	"chain"
	"testing"

	"gno.land/p/nt/testutils/v0"
)

func TestProtocolHardeningLifecycle(cur realm, t *testing.T) {
	vaultAddr := cur.Address()
	admin := adminAddr
	sponsor := testutils.TestAddress("h_sponsor")
	contractorA := testutils.TestAddress("h_contractor_a")
	contractorB := testutils.TestAddress("h_contractor_b")
	aiAgent := testutils.TestAddress("h_agent")

	testing.SkipHeights(100_000)

	testing.SetOriginCaller(admin)
	testing.SetRealm(testing.NewUserRealm(admin))
	SetGuardrailPolicy(cross(cur), aiAgent, 50_000_000, 150_000_000, 5, true, false)
	IssueBadge(cross(cur), contractorA, "BuilderA", "gc_license", "General Contractor")
	IssueBadge(cross(cur), contractorB, "BuilderB", "gc_license", "General Contractor")

	testing.IssueCoins(vaultAddr, chain.Coins{chain.NewCoin("ugnot", 30_000_000)})
	testing.SetOriginCaller(sponsor)
	testing.SetRealm(testing.NewUserRealm(sponsor))
	testing.SetOriginSend(chain.Coins{chain.NewCoin("ugnot", 30_000_000)})
	vaultID := CreateVault(
		cross(cur),
		"Hardening Test Rehab",
		contractorA,
		[]string{"Tranche 1: Demo", "Tranche 2: Finish"},
		[]string{"gc_license", "gc_license"},
		[]int64{10_000_000, 20_000_000},
	)
	testing.SetOriginSend(nil)

	// 1. Contractor A submits bad proof -> AI rejects -> Contractor A resubmits -> AI approves
	testing.SetOriginCaller(contractorA)
	testing.SetRealm(testing.NewUserRealm(contractorA))
	SubmitProof(cross(cur), vaultID, 0, "ipfs://QmBlurryPhoto")

	testing.SetOriginCaller(aiAgent)
	testing.SetRealm(testing.NewUserRealm(aiAgent))
	RejectMilestone(cross(cur), vaultID, 0, "Blurry photo; missing permit stamp")
	if getVault(vaultID).Milestones[0].Status != StatusRejected {
		t.Fatalf("expected milestone 0 to be StatusRejected")
	}

	testing.SetOriginCaller(contractorA)
	testing.SetRealm(testing.NewUserRealm(contractorA))
	SubmitProof(cross(cur), vaultID, 0, "ipfs://QmClearPermitPhoto")

	testing.SetOriginCaller(aiAgent)
	testing.SetRealm(testing.NewUserRealm(aiAgent))
	AIAuditAndRelease(cross(cur), vaultID, 0, "Clear photo verified")

	// 2. Sponsor swaps contractor to B -> A can no longer submit
	testing.SetOriginCaller(sponsor)
	testing.SetRealm(testing.NewUserRealm(sponsor))
	SwapContractor(cross(cur), vaultID, contractorB, "Contractor A delayed")

	testing.SetOriginCaller(contractorA)
	testing.SetRealm(testing.NewUserRealm(contractorA))
	if revive(func() { SubmitProof(cross(cur), vaultID, 1, "ipfs://QmOldContractor") }) == nil {
		t.Fatalf("expected old contractor to be blocked after swap")
	}

	// 3. Sponsor cancels vault -> receives exact 20_000_000 ugnot unreleased balance
	testing.SetOriginCaller(sponsor)
	testing.SetRealm(testing.NewUserRealm(sponsor))
	refunded := CancelVault(cross(cur), vaultID, "Scope terminated by sponsor")
	if refunded != 20_000_000 {
		t.Fatalf("expected 20_000_000 refunded, got %d", refunded)
	}

	// Double-cancel and post-cancel SubmitProof must panic
	if revive(func() { CancelVault(cross(cur), vaultID, "double cancel") }) == nil {
		t.Fatalf("expected double CancelVault to panic")
	}
	testing.SetOriginCaller(contractorB)
	testing.SetRealm(testing.NewUserRealm(contractorB))
	if revive(func() { SubmitProof(cross(cur), vaultID, 1, "ipfs://QmAfterCancel") }) == nil {
		t.Fatalf("expected SubmitProof to panic on cancelled vault")
	}
}
