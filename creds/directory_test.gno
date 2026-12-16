package idox_creds

import (
	"strings"
	"testing"
)

func TestRoleAndVerticalDirectory(cur realm, t *testing.T) {
	admin := address("g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5")
	recipient := address("g1sn5uk23fqjr9u28y4g8lp53taxfugg80vplfp0")

	adminAddr = admin
	testing.SetOriginCaller(admin)

	// Default vertical check: construction is baked in (enabled:false), grants is enabled:true
	dirJSON := RenderDirectoryJSON()
	if !strings.Contains(dirJSON, `"id":"construction","label":"Construction & RWA Rehab (Baked-In)","enabled":false`) {
		t.Fatalf("expected construction vertical baked in as disabled, got %s", dirJSON)
	}

	// Add a custom role via UpsertRole and toggle it onto launchpad
	UpsertRole(cross(cur), "token_auditor", "Tokenomics Auditor", "Verifies launchpad vesting & liquidity locks", true)
	ToggleVerticalRole(cross(cur), "launchpad", "token_auditor", true)

	// Minting with the newly added directory role succeeds
	id := MintCredential(cross(cur), recipient, "token_auditor", "VESTING_CHECK", "GLOBAL", 500, "QmAud", "slug", "bio")
	if id == 0 {
		t.Fatal("expected non-zero credential ID for new directory role")
	}

	// Deactivating the role blocks new mints
	UpsertRole(cross(cur), "token_auditor", "Tokenomics Auditor", "Paused", false)
	if revive(func() {
		MintCredential(cross(cur), recipient, "token_auditor", "VESTING_CHECK", "GLOBAL", 500, "QmAud2", "slug2", "bio2")
	}) == nil {
		t.Fatal("expected panic when minting deactivated directory role")
	}
}
