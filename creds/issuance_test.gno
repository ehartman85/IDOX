package idox_creds

import (
	"testing"
)

func TestPhasedIssuerAndGovernanceHooks(cur realm, t *testing.T) {
	admin := address("g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5")
	underwriter := address("g19ursku6szdccz6q3srf8wp870ns0vut3afpwz6")
	borrower := address("g1sn5uk23fqjr9u28y4g8lp53taxfugg80vplfp0")
	govAddr := address("g1us8428u2a5satrlxzagqqa5m6vmuze025anjlj")

	adminAddr = admin
	testing.SetOriginCaller(admin)

	// Phase 2: Root admin delegates scoped borrower issuance (max 1 mint, FL only) to underwriter
	GrantIssuerRights(cross(cur), underwriter, "borrower", "FL", 1, 1000, "")

	// Underwriter mints 1 FL borrower credential -> succeeds
	testing.SetOriginCaller(underwriter)
	id := MintCredential(cross(cur), borrower, "borrower", "VERIFIED_BORROWER", "FL", 500, "QmDoc", "slug", "bio")
	if id == 0 {
		t.Fatal("expected non-zero credential ID")
	}

	// Second mint by same underwriter exceeds MaxMints (1) -> must panic
	if revive(func() {
		MintCredential(cross(cur), borrower, "borrower", "VERIFIED_BORROWER", "FL", 500, "QmDoc2", "slug2", "bio2")
	}) == nil {
		t.Fatal("expected panic when issuer mint quota exhausted")
	}

	// Phase 3: Enable governance sign-off
	testing.SetOriginCaller(admin)
	SetGovernanceConfig(cross(cur), govAddr, true)

	// Admin minting privileged "auditor" role without gov approval -> must panic
	if revive(func() {
		MintCredential(cross(cur), borrower, "auditor", "LEAD_AUDITOR", "FL", 500, "QmAud", "slug3", "bio3")
	}) == nil {
		t.Fatal("expected panic when governance sign-off required for auditor role")
	}

	// Governance realm directly mints auditor role -> succeeds
	testing.SetOriginCaller(govAddr)
	audID := MintCredential(cross(cur), borrower, "auditor", "LEAD_AUDITOR", "FL", 500, "QmAud", "slug3", "bio3")
	if audID == 0 {
		t.Fatal("expected governance realm mint to succeed")
	}
}
