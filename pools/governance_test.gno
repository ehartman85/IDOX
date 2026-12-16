package idox_pools

import (
	"testing"

	"gno.land/p/nt/testutils/v0"
)

func TestTriPartyDraftAndToggleableGovernance(cur realm, t *testing.T) {
	funder := testutils.TestAddress("funder_dao")
	client := testutils.TestAddress("client_owner")
	contractor := testutils.TestAddress("gc_rfp")
	govDAO := testutils.TestAddress("protocol_govdao")

	// 1. Create a DAO Grant draft (preloads 0% retainage, ParamsMutable=true)
	testing.SetRealm(testing.NewUserRealm(govDAO))
	id := CreateVaultDraft(
		cross(cur),
		PoolTypeDAOGrant,
		"Gno Ecosystem Security Audit Grant",
		"GRANT-2026-01",
		funder,
		client,
		contractor,
		govDAO,
		"ipfs://QmAcceptedRFPv1",
		100_000_000,
	)

	d := getDraft(id)
	if d.RetainageBps != 0 || !d.Gov.ParamsMutable || d.Gov.ParamAdmin != govDAO {
		t.Fatalf("unexpected DAOGrant preset values")
	}

	// 2. Funder signs, then Client customizes -> Funder's signature must reset
	testing.SetRealm(testing.NewUserRealm(funder))
	if activated := SignVaultTerms(cross(cur), id); activated {
		t.Fatalf("should not activate after 1/3 signatures")
	}

	testing.SetRealm(testing.NewUserRealm(client))
	CustomizeDraft(cross(cur), id, govDAO, true, 500, 1000, 40_000_000, 100, "ipfs://QmAcceptedRFPv2")
	if d.SignOff.FunderSigned {
		t.Fatalf("expected CustomizeDraft to reset FunderSigned")
	}

	// 3. All 3 parties sign -> auto-activates on 3rd signature
	testing.SetRealm(testing.NewUserRealm(funder))
	SignVaultTerms(cross(cur), id)
	testing.SetRealm(testing.NewUserRealm(client))
	SignVaultTerms(cross(cur), id)
	testing.SetRealm(testing.NewUserRealm(contractor))
	if activated := SignVaultTerms(cross(cur), id); !activated || d.Status != DraftStatusActive {
		t.Fatalf("expected vault to activate on 3rd signature")
	}

	// 4. ParamAdmin updates active params while ParamsMutable is true
	testing.SetRealm(testing.NewUserRealm(govDAO))
	UpdateActiveParams(cross(cur), id, 30_000_000, 50)
	if d.MaxSinglePayout != 30_000_000 {
		t.Fatalf("expected MaxSinglePayout to update to 30_000_000")
	}

	// 5. ParamAdmin locks ParamsMutable -> further edits or re-enabling must panic
	ToggleParamsMutable(cross(cur), id, false)
	if rec := revive(func() { UpdateActiveParams(cross(cur), id, 20_000_000, 10) }); rec == nil {
		t.Fatalf("expected panic when updating locked parameters")
	}
	if rec := revive(func() { ToggleParamsMutable(cross(cur), id, true) }); rec == nil {
		t.Fatalf("expected panic when trying to unlock permanently locked parameters")
	}
}
