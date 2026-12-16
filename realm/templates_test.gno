package idox

import (
	"chain"
	"strings"
	"testing"
)

func TestContractTemplatesAndJSONRoutes(cur realm, t *testing.T) {
	admin := address("g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5")
	borrower := address("g1sn5uk23fqjr9u28y4g8lp53taxfugg80vplfp0")
	contractor := address("g19ursku6szdccz6q3srf8wp870ns0vut3afpwz6")

	testing.IssueCoins(chain.PackageAddress("gno.land/r/edwin/idox"), chain.Coins{chain.NewCoin("ugnot", 200000)})

	adminAddr = admin
	testing.SetOriginCaller(admin)
	testing.SetRealm(testing.NewUserRealm(admin))

	RegisterTemplate(
		cross(cur),
		"roof-rehab-v1",
		"Residential Re-Roof Escrow",
		"construction",
		[]string{"Tear-Off & Decking", "Dry-In & Flashing", "Final Install"},
		[]string{"ROOFING", "ROOFING", "ROOFING"},
		[]int64{3000, 3000, 4000},
		"QmRubricRoofV1",
	)

	if !strings.Contains(Render("json/templates"), `"id":"roof-rehab-v1"`) {
		t.Fatal("expected roof-rehab-v1 in json/templates")
	}

	testing.SetOriginCaller(borrower)
	testing.SetRealm(testing.NewUserRealm(borrower))
	testing.SetOriginSend(chain.Coins{chain.NewCoin("ugnot", 100000)})

	vID := CreateVaultFromTemplate(cross(cur), "roof-rehab-v1", "123 Oak St Re-Roof", contractor, 100000, "QmAgreement123")
	v := getVault(vID)
	if len(v.Milestones) != 3 || v.Milestones[0].Allocation != 30000 || v.Milestones[2].Allocation != 40000 {
		t.Fatalf("unexpected milestone splits: %+v", v.Milestones)
	}

	testing.SetOriginCaller(contractor)
	testing.SetRealm(testing.NewUserRealm(contractor))
	SubmitProof(cross(cur), vID, 0, "QmProofDecking01")

	pending := Render("json/pending")
	if !strings.Contains(pending, `"proof_hash":"QmProofDecking01"`) {
		t.Fatalf("expected submitted milestone in json/pending, got %s", pending)
	}
}
