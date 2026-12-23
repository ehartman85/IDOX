package idox

import (
	"chain"
	"testing"

	"gno.land/p/nt/testutils/v0"
)

func TestAsymmetricAutoExpiringPauseAndNonTrappingCancel(cur realm, t *testing.T) {
	vaultAddr := cur.Address()
	admin := adminAddr
	guardian := testutils.TestAddress("pause_guardian")
	sponsor := testutils.TestAddress("pause_sponsor_v2")
	contractor := testutils.TestAddress("pause_contractor_v2")
	aiAgent := testutils.TestAddress("pause_agent_v2")
	stranger := testutils.TestAddress("pause_stranger_v2")

	testing.SkipHeights(1_500_000)

	testing.SetOriginCaller(admin)
	testing.SetRealm(testing.NewUserRealm(admin))
	SetGuardrailPolicy(cross(cur), aiAgent, 50_000_000, 150_000_000, 5, true, false)

	testing.SetOriginCaller(admin)
	testing.SetRealm(testing.NewUserRealm(admin))
	SetGuardian(cross(cur), guardian)

	testing.SetOriginCaller(admin)
	testing.SetRealm(testing.NewUserRealm(admin))
	IssueBadge(cross(cur), contractor, "GuardBuilder", "gc_license", "Licensed General Contractor")

	testing.IssueCoins(vaultAddr, chain.Coins{chain.NewCoin("ugnot", 40_000_000)})
	testing.SetOriginCaller(sponsor)
	testing.SetRealm(testing.NewUserRealm(sponsor))
	testing.SetOriginSend(chain.Coins{chain.NewCoin("ugnot", 40_000_000)})

	vaultID := CreateVault(
		cross(cur),
		"Non-Trapping Pause Vault",
		contractor,
		[]string{"Milestone 1", "Milestone 2"},
		[]string{"gc_license", "gc_license"},
		[]int64{20_000_000, 20_000_000},
	)
	testing.SetOriginSend(nil)

	testing.SetOriginCaller(contractor)
	testing.SetRealm(testing.NewUserRealm(contractor))
	SubmitProof(cross(cur), vaultID, 0, "ipfs://QmNonTrappingProof0")

	// 1. Stranger cannot pause; guardian cannot exceed MaxPauseBlocks
	testing.SetOriginCaller(stranger)
	testing.SetRealm(testing.NewUserRealm(stranger))
	if revive(func() { TriggerEmergencyPause(cross(cur), 50) }) == nil {
		t.Fatal("expected panic when stranger triggers pause")
	}

	testing.SetOriginCaller(guardian)
	testing.SetRealm(testing.NewUserRealm(guardian))
	if revive(func() { TriggerEmergencyPause(cross(cur), MaxPauseBlocks+1) }) == nil {
		t.Fatal("expected panic when guardian exceeds MaxPauseBlocks")
	}

	// 2. Guardian engages 40-block pause -> automated AI release is blocked
	testing.SetOriginCaller(guardian)
	testing.SetRealm(testing.NewUserRealm(guardian))
	TriggerEmergencyPause(cross(cur), 40)
	if !policy.IsPaused() {
		t.Fatal("expected policy.IsPaused() == true")
	}

	testing.SkipHeights(10)
	testing.SetOriginCaller(aiAgent)
	testing.SetRealm(testing.NewUserRealm(aiAgent))
	if revive(func() {
		AIAuditAndRelease(cross(cur), vaultID, 0, "Should block while paused")
	}) == nil {
		t.Fatal("expected AIAuditAndRelease to panic while paused")
	}

	// 3. Guardian cannot lift pause early via SetGuardrailPolicy
	testing.SetOriginCaller(guardian)
	testing.SetRealm(testing.NewUserRealm(guardian))
	if revive(func() {
		SetGuardrailPolicy(cross(cur), aiAgent, 50_000_000, 150_000_000, 5, true, false)
	}) == nil {
		t.Fatal("expected guardian call to SetGuardrailPolicy to panic")
	}

	// 4. Non-trapping invariant: sponsor can still CancelVault and reclaim funds WHILE paused
	testing.SetOriginCaller(sponsor)
	testing.SetRealm(testing.NewUserRealm(sponsor))
	refunded := CancelVault(cross(cur), vaultID, "Sponsor exit during pause")
	if refunded != 40_000_000 {
		t.Fatalf("expected full 40_000_000 refund while paused, got %d", refunded)
	}

	// 5. Auto-expiry: advancing past the remaining pause window lifts pause automatically
	testing.SkipHeights(35)
	if policy.IsPaused() {
		t.Fatal("expected emergency pause to auto-expire without admin intervention")
	}
}
