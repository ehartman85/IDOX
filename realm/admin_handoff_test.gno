package idox

import (
	"chain"
	"testing"

	"gno.land/p/nt/testutils/v0"
)

func TestIdoxTwoStepRealmAdminHandoff(cur realm, t *testing.T) {
	origAdmin := adminAddr
	origPending := pendingAdmin
	defer func() {
		adminAddr = origAdmin
		pendingAdmin = origPending
	}()

	govRealmPath := "gno.land/r/gov/dao"
	govAddr := chain.PackageAddress(govRealmPath)
	aiAgent := testutils.TestAddress("handoff_agent")

	testing.SetOriginCaller(origAdmin)
	testing.SetRealm(testing.NewUserRealm(origAdmin))
	ProposeAdmin(cross(cur), govAddr)
	if PendingAdmin() != govAddr {
		t.Fatalf("expected pendingAdmin=%s, got %s", govAddr, PendingAdmin())
	}

	if revive(func() { AcceptAdmin(cross(cur)) }) == nil {
		t.Fatal("expected panic when old admin attempts AcceptAdmin")
	}

	testing.SetRealm(testing.NewCodeRealm(govRealmPath))
	AcceptAdmin(cross(cur))
	if Admin() != govAddr || PendingAdmin() != "" {
		t.Fatalf("expected Admin()=%s, got %s", govAddr, Admin())
	}

	testing.SetOriginCaller(origAdmin)
	testing.SetRealm(testing.NewUserRealm(origAdmin))
	if revive(func() {
		SetGuardrailPolicy(cross(cur), aiAgent, 25_000_000, 100_000_000, 5, true, false)
	}) == nil {
		t.Fatal("expected former admin call to SetGuardrailPolicy to panic")
	}

	testing.SetRealm(testing.NewCodeRealm(govRealmPath))
	SetGuardrailPolicy(cross(cur), aiAgent, 25_000_000, 100_000_000, 5, true, false)
	if policy.AgentAddr != aiAgent || policy.MaxSinglePayout != 25_000_000 {
		t.Fatal("expected governance realm policy update to succeed")
	}
}
