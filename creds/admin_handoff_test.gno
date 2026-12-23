package idox_creds

import (
	"chain"
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
)

func TestCredsTwoStepRealmAdminHandoff(cur realm, t *testing.T) {
	origAdmin := adminAddr
	origPending := pendingAdmin
	origGov := governanceRealm
	origReqGov := requireGovSignOff
	defer func() {
		adminAddr = origAdmin
		pendingAdmin = origPending
		governanceRealm = origGov
		requireGovSignOff = origReqGov
	}()

	solo := testutils.TestAddress("creds_solo_admin")
	stranger := testutils.TestAddress("creds_stranger")
	recipient := testutils.TestAddress("creds_recipient")
	govRealmPath := "gno.land/r/gov/dao"
	govAddr := chain.PackageAddress(govRealmPath)

	adminAddr = solo
	pendingAdmin = ""
	governanceRealm = ""
	requireGovSignOff = false

	// 1. Stranger cannot propose or cancel
	testing.SetRealm(testing.NewUserRealm(stranger))
	if revive(func() { ProposeAdmin(cross(cur), stranger) }) == nil {
		t.Fatal("expected panic when stranger calls ProposeAdmin")
	}

	// 2. Solo admin proposes governance realm, tests cancel, then re-proposes
	testing.SetRealm(testing.NewUserRealm(solo))
	ProposeAdmin(cross(cur), govAddr)
	if PendingAdmin() != govAddr || Admin() != solo {
		t.Fatalf("expected pending=%s admin=%s", govAddr, solo)
	}

	CancelAdminTransfer(cross(cur))
	if PendingAdmin() != "" {
		t.Fatalf("expected empty pendingAdmin after cancel, got %s", PendingAdmin())
	}

	ProposeAdmin(cross(cur), govAddr)

	// 3. Old admin cannot self-accept on behalf of governance realm
	if revive(func() { AcceptAdmin(cross(cur)) }) == nil {
		t.Fatal("expected panic when old admin attempts AcceptAdmin")
	}

	// 4. Governance realm completes cross-realm AcceptAdmin
	testing.SetRealm(testing.NewCodeRealm(govRealmPath))
	AcceptAdmin(cross(cur))
	if Admin() != govAddr || PendingAdmin() != "" {
		t.Fatalf("expected admin=%s after accept, got %s", govAddr, Admin())
	}

	// 5. Former solo EOA is locked out of root actions
	testing.SetRealm(testing.NewUserRealm(solo))
	if revive(func() { UpsertRole(cross(cur), "council_reviewer", "Council Reviewer", "Test", true) }) == nil {
		t.Fatal("expected panic when former admin calls UpsertRole")
	}

	// 6. Governance realm now holds full root admin authority (directory, mint, revoke)
	testing.SetRealm(testing.NewCodeRealm(govRealmPath))
	UpsertRole(cross(cur), "council_reviewer", "Council Reviewer", "DAO council reviewer", true)
	tokID := MintCredential(cross(cur), recipient, "council_reviewer", "COUNCIL_BADGE", "GLOBAL", 500, "QmGovDoc", "gov-slug", "gov-bio")
	if tokID == 0 {
		t.Fatal("expected governance realm mint to succeed")
	}
	RevokeCredential(cross(cur), tokID, "term ended")

	if got := Render("json/admin"); !strings.Contains(got, govAddr.String()) {
		t.Fatalf("unexpected json/admin output: %s", got)
	}
}
