package idox_appraisal

import (
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
)

func tryAppend(cur realm, loc string, poolID uint64, kind, title string, c address, badge string, amt int64, proof, insp string) bool {
	return revive(func() {
		AppendRecord(cross(cur), loc, poolID, kind, title, c, badge, amt, proof, insp)
	}) != nil
}

func tryTransferAppraisal(cur realm, loc string, newOwner address) bool {
	return revive(func() {
		TransferAppraisal(cross(cur), loc, newOwner)
	}) != nil
}

func TestPropertyAppraisalLifecycleAndTransfer(cur realm, t *testing.T) {
	seller := testutils.TestAddress("seller")
	buyer := testutils.TestAddress("buyer")
	contractor := testutils.TestAddress("contractor")
	poolKeeper := testutils.TestAddress("pool_keeper")
	stranger := testutils.TestAddress("stranger")
	loc := "US-FL-ALACHUA-01234"

	testing.SetOriginCaller(adminAddr)
	testing.SetRealm(testing.NewUserRealm(adminAddr))
	AuthorizeRecorder(cross(cur), poolKeeper, true)
	RegisterProperty(cross(cur), loc, "US-FL-ALACHUA", "sha256:deed-apn-01234", seller, "appraisal-dossier-01234")

	testing.SetOriginCaller(poolKeeper)
	testing.SetRealm(testing.NewUserRealm(poolKeeper))
	AppendRecord(cross(cur), loc, 1, KindMilestone, "Demo & Framing", contractor, "gc_license", 4000, "ipfs://QmFrame1", "")
	AppendRecord(cross(cur), loc, 1, KindChangeOrder, "Replace rotted rim joist", contractor, "gc_license", 800, "ipfs://QmJoist2", "")
	AppendRecord(cross(cur), loc, 1, KindInspection, "Municipal Framing Sign-Off", contractor, "gc_license", 0, "ipfs://QmInsp3", "ALACHUA-INSP-42")

	if GetRecordCount(loc) != 3 || GetTotalVerifiedSpend(loc) != 4800 {
		t.Fatalf("unexpected appraisal totals: count=%d spend=%d", GetRecordCount(loc), GetTotalVerifiedSpend(loc))
	}

	testing.SetOriginCaller(stranger)
	testing.SetRealm(testing.NewUserRealm(stranger))
	if !tryAppend(cur, loc, 1, KindMilestone, "Fake Work", stranger, "gc_license", 9999, "ipfs://QmFake", "") {
		t.Fatalf("expected panic for unauthorized recorder")
	}

	testing.SetOriginCaller(seller)
	testing.SetRealm(testing.NewUserRealm(seller))
	TransferAppraisal(cross(cur), loc, buyer)

	if !tryTransferAppraisal(cur, loc, stranger) {
		t.Fatalf("expected panic when former owner attempts transfer")
	}

	detail := Render("property/" + loc)
	if !strings.Contains(detail, "ALACHUA-INSP-42") || !strings.Contains(detail, "/api/x402/appraisal-dossier-01234") {
		t.Fatalf("unexpected property detail render:\n%s", detail)
	}
	feed := Render("feed")
	if !strings.Contains(feed, "PROPERTY|US-FL-ALACHUA-01234|US-FL-ALACHUA|"+buyer.String()+"|3|4800") {
		t.Fatalf("unexpected feed render:\n%s", feed)
	}
}
