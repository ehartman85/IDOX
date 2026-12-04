package idox_token

import (
	"crypto/sha256"
	"encoding/hex"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/ufmt/v0"
)

func TestIdox100MSupplyVestingAndBurn(cur realm, t *testing.T) {
	if TotalSupply() != 100_000_000_000_000 {
		t.Fatalf("expected 100,000,000 IDOX total supply, got %d", TotalSupply())
	}

	alice := testutils.TestAddress("alice")
	bob := testutils.TestAddress("bob")
	devTeam := testutils.TestAddress("dev_team")

	// 1. Test 10% (10,000,000 IDOX) Airdrop claim
	amtAlice := int64(5_000_000)
	amtBob := int64(10_000_000)
	leafA := sha256.Sum256([]byte(ufmt.Sprintf("%s:%d", alice.String(), amtAlice)))
	leafB := sha256.Sum256([]byte(ufmt.Sprintf("%s:%d", bob.String(), amtBob)))

	var combined []byte
	if bytesLess(leafA[:], leafB[:]) {
		combined = append(append(combined, leafA[:]...), leafB[:]...)
	} else {
		combined = append(append(combined, leafB[:]...), leafA[:]...)
	}
	rootSum := sha256.Sum256(combined)
	rootHex := hex.EncodeToString(rootSum[:])

	testing.SetRealm(testing.NewUserRealm(govAddr))
	GovSetAirdropWindow(cross(cur), rootHex, 100)

	testing.SetRealm(testing.NewUserRealm(alice))
	ClaimAirdrop(cross(cur), amtAlice, hex.EncodeToString(leafB[:]))
	if BalanceOf(alice) != amtAlice {
		t.Fatalf("alice balance = %d, want %d", BalanceOf(alice), amtAlice)
	}

	// 2. Test all 4 distribution buckets including 10% multi-vertical reserve
	testing.SetRealm(testing.NewUserRealm(govAddr))
	GovDistribute(cross(cur), "builder", bob, 1_000_000_000)
	GovDistribute(cross(cur), "lp", bob, 2_000_000_000)
	GovDistribute(cross(cur), "treasury", bob, 3_000_000_000)
	GovDistribute(cross(cur), "reserve", bob, 4_000_000_000)
	if BalanceOf(bob) != 10_000_000_000 {
		t.Fatalf("bob balance = %d, want 10000000000", BalanceOf(bob))
	}

	// 3. Test 15% Dev Team vesting: 10% linear + 5% milestone bonus
	GovConfigureTeamVesting(cross(cur), devTeam, 0, 10)
	GovUnlockTeamMilestone(cross(cur), "v2_multi_vertical_pools", 1_000_000_000_000)
	if BalanceOf(devTeam) != 1_000_000_000_000 {
		t.Fatalf("devTeam milestone balance = %d, want 1000000000000", BalanceOf(devTeam))
	}

	// 4. Test deflationary Burn sink on Alice's tokens
	testing.SetRealm(testing.NewUserRealm(alice))
	Burn(cross(cur), 2_000_000)
	if BalanceOf(alice) != 3_000_000 || TotalBurned() != 2_000_000 {
		t.Fatalf("burn accounting mismatch: bal=%d burned=%d", BalanceOf(alice), TotalBurned())
	}
	if TotalSupply() != 100_000_000_000_000-2_000_000 {
		t.Fatalf("total supply did not decrease after Burn: %d", TotalSupply())
	}
}
