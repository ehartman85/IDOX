package idox_creds

import (
	"encoding/hex"
	"strconv"
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
)

func TestMerkleCommitmentAndRevocationProofs(cur realm, t *testing.T) {
	u1 := testutils.TestAddress("merkle_u1")
	u2 := testutils.TestAddress("merkle_u2")
	u3 := testutils.TestAddress("merkle_u3")

	testing.SetRealm(testing.NewUserRealm(adminAddr))
	id1 := MintCredential(cross(cur), u1, RoleContractor, "MASTER_ELEC", "FL", 1000, "ipfs://doc1", "", "")
	testing.SetRealm(testing.NewUserRealm(adminAddr))
	id2 := MintCredential(cross(cur), u2, RoleInspector, "INSPECTOR_BLDG", "FL", 1000, "ipfs://doc2", "", "")
	testing.SetRealm(testing.NewUserRealm(adminAddr))
	id3 := MintCredential(cross(cur), u3, RoleContractor, "GC_LICENSE", "TX", 1000, "ipfs://doc3", "", "")

	rootBefore := GetActiveMerkleRoot()
	if len(rootBefore) != 64 {
		t.Fatalf("expected 64-char hex active root, got %q", rootBefore)
	}

	ids, leaves := collectActiveLeaves()
	if len(ids) < 3 {
		t.Fatalf("expected at least 3 active leaves, got %d", len(ids))
	}
	for i, leaf := range leaves {
		auntsHex := hex.EncodeToString(buildSimpleAunts(leaves, i))
		if !VerifyCredentialProof(string(leaf), i, len(leaves), auntsHex) {
			t.Fatalf("valid proof failed for index=%d tokenID=%d", i, ids[i])
		}
		if VerifyCredentialProof(string(leaf)+"TAMPER", i, len(leaves), auntsHex) {
			t.Fatalf("tampered leaf unexpectedly verified for index=%d", i)
		}
	}

	if !strings.Contains(Render("json/commitment"), rootBefore) {
		t.Fatalf("Render(json/commitment) missing active root %s", rootBefore)
	}
	proofRoute := "json/proof/" + strconv.FormatUint(id1, 10)
	if !strings.Contains(Render(proofRoute), `"found":true`) {
		t.Fatalf("Render(%s) expected found:true, got %s", proofRoute, Render(proofRoute))
	}

	testing.SetRealm(testing.NewUserRealm(adminAddr))
	RevokeCredential(cross(cur), id2, "expired bond")

	rootAfter := GetActiveMerkleRoot()
	if rootAfter == rootBefore {
		t.Fatalf("active root did not change after revocation")
	}
	if !strings.Contains(GetActiveProofJSON(id2), `"found":false`) {
		t.Fatalf("revoked credential %d still returned active proof", id2)
	}

	ids2, leaves2 := collectActiveLeaves()
	for i, leaf := range leaves2 {
		if ids2[i] == id1 || ids2[i] == id3 {
			auntsHex := hex.EncodeToString(buildSimpleAunts(leaves2, i))
			if !VerifyCredentialProof(string(leaf), i, len(leaves2), auntsHex) {
				t.Fatalf("post-revoke proof failed for tokenID=%d", ids2[i])
			}
		}
	}
}
