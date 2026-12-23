package idox

import (
	"chain"
	"testing"

	"gno.land/p/nt/testutils/v0"
)

func TestSovereignVaultControls(cur realm, t *testing.T) {
	origPolicy := policy
	origLogs := auditLogs
	origDaily := dailySpent
	origWindow := windowStartBk
	defer func() {
		policy = origPolicy
		auditLogs = origLogs
		dailySpent = origDaily
		windowStartBk = origWindow
	}()

	vaultAddr := cur.Address()
	admin := adminAddr
	sponsor := testutils.TestAddress("sov_sponsor")
	contractorA := testutils.TestAddress("sov_contractor_a")
	contractorB := testutils.TestAddress("sov_contractor_b")
	aiAgent := testutils.TestAddress("sov_agent")
	stranger := testutils.TestAddress("sov_stranger")

	testing.SkipHeights(2_000_000)

	testing.SetOriginCaller(admin)
	testing.SetRealm(testing.NewUserRealm(admin))
	SetGuardrailPolicy(cross(cur), aiAgent, 50_000_000, 150_000_000, 5, true, false)

	testing.SetOriginCaller(admin)
	testing.SetRealm(testing.NewUserRealm(admin))
	IssueBadge(cross(cur), contractorA, "SovBuilderA", "gc_license", "Licensed General Contractor")

	// Fund Vault A (40 GNOT) and Vault B (20 GNOT)
	testing.IssueCoins(vaultAddr, chain.Coins{chain.NewCoin("ugnot", 60_000_000)})

	testing.SetOriginCaller(sponsor)
	testing.SetRealm(testing.NewUserRealm(sponsor))
	testing.SetOriginSend(chain.Coins{chain.NewCoin("ugnot", 60_000_000)})
	vaultA := CreateVault(
		cross(cur),
		"Self-Managed Vault A",
		contractorA,
		[]string{"Step 1", "Step 2"},
		[]string{"gc_license", "gc_license"},
		[]int64{20_000_000, 20_000_000},
	)

	vaultB := CreateVault(
		cross(cur),
		"Direct Release Vault B",
		contractorB,
		[]string{"Deliverable 1"},
		[]string{"gc_license"},
		[]int64{20_000_000},
	)
	testing.SetOriginSend(nil)

	testing.SetOriginCaller(contractorA)
	testing.SetRealm(testing.NewUserRealm(contractorA))
	SubmitProof(cross(cur), vaultA, 0, "ipfs://QmSovProofA0")

	testing.SetOriginCaller(contractorB)
	testing.SetRealm(testing.NewUserRealm(contractorB))
	SubmitProof(cross(cur), vaultB, 0, "ipfs://QmSovProofB0")

	// 1. Per-vault pause: stranger blocked; sponsor pauses Vault A, blocks AI, then clears early
	testing.SetOriginCaller(stranger)
	testing.SetRealm(testing.NewUserRealm(stranger))
	if revive(func() { SetVaultPause(cross(cur), vaultA, 30) }) == nil {
		t.Fatal("expected panic when stranger calls SetVaultPause")
	}

	testing.SetOriginCaller(sponsor)
	testing.SetRealm(testing.NewUserRealm(sponsor))
	SetVaultPause(cross(cur), vaultA, 30)
	if !getVault(vaultA).IsVaultPaused() {
		t.Fatal("expected Vault A to be paused")
	}

	testing.SkipHeights(10)
	testing.SetOriginCaller(aiAgent)
	testing.SetRealm(testing.NewUserRealm(aiAgent))
	if revive(func() { AIAuditAndRelease(cross(cur), vaultA, 0, "Blocked by vault pause") }) == nil {
		t.Fatal("expected AIAuditAndRelease to panic during per-vault pause")
	}

	testing.SetOriginCaller(sponsor)
	testing.SetRealm(testing.NewUserRealm(sponsor))
	SetVaultPause(cross(cur), vaultA, 0)
	if getVault(vaultA).IsVaultPaused() {
		t.Fatal("expected SetVaultPause(0) to clear per-vault pause")
	}

	// 2. Self-managed opt-out: sponsor locks Vault A; admin engages global pause & 1 ugnot caps
	testing.SetOriginCaller(sponsor)
	testing.SetRealm(testing.NewUserRealm(sponsor))
	LockSelfManaged(cross(cur), vaultA)

	testing.SetOriginCaller(admin)
	testing.SetRealm(testing.NewUserRealm(admin))
	SetGuardrailPolicy(cross(cur), aiAgent, 1, 1, 999999, true, true)

	// Vault A still executes via its frozen PolicySnap despite global pause & slashed caps
	testing.SkipHeights(10)
	testing.SetOriginCaller(aiAgent)
	testing.SetRealm(testing.NewUserRealm(aiAgent))
	AIAuditAndRelease(cross(cur), vaultA, 0, "Self-managed snapshot release")
	if got := getVault(vaultA).ReleasedAmount; got != 20_000_000 {
		t.Fatalf("expected 20_000_000 released on self-managed Vault A, got %d", got)
	}

	// 3. Direct SponsorApproveAndRelease works under BOTH global pause AND per-vault pause,
	//    even when contractorB has no admin-created profile
	testing.SetOriginCaller(sponsor)
	testing.SetRealm(testing.NewUserRealm(sponsor))
	SetVaultPause(cross(cur), vaultB, 50)

	testing.SetOriginCaller(stranger)
	testing.SetRealm(testing.NewUserRealm(stranger))
	if revive(func() { SponsorApproveAndRelease(cross(cur), vaultB, 0, "Unauthorized") }) == nil {
		t.Fatal("expected panic when stranger calls SponsorApproveAndRelease")
	}

	testing.SetOriginCaller(sponsor)
	testing.SetRealm(testing.NewUserRealm(sponsor))
	SponsorApproveAndRelease(cross(cur), vaultB, 0, "Sponsor direct approval")
	if got := getVault(vaultB).ReleasedAmount; got != 20_000_000 {
		t.Fatalf("expected 20_000_000 released via SponsorApproveAndRelease, got %d", got)
	}
}
