package idox_cdp

import (
	"chain"
	"testing"

	"gno.land/p/nt/testutils/v0"
)

type mockLPCustody struct {
	locked   map[uint64]address
	yieldMap map[uint64]int64
}

func (m *mockLPCustody) LockPosition(_ realm, owner address, _ string, positionID uint64, _, _ int32) error {
	m.locked[positionID] = owner
	return nil
}

func (m *mockLPCustody) HarvestRewards(_ realm, positionID uint64) (int64, error) {
	amt := m.yieldMap[positionID]
	m.yieldMap[positionID] = 0
	return amt, nil
}

func (m *mockLPCustody) ReleasePosition(_ realm, to address, positionID uint64) error {
	m.locked[positionID] = to
	return nil
}

type mockPoolRouter struct {
	routedTotal int64
}

func (m *mockPoolRouter) RouteReserve(_ realm, _ uint64, amount int64, _ chain.Coins) error {
	m.routedTotal += amount
	return nil
}

func trySetAdapters(cur realm, lp LPCustodyAdapter, router PoolRouterAdapter) (panicked bool) {
	return revive(func() {
		SetCustodyAdapters(cross(cur), lp, router)
	}) != nil
}

func TestCustodyAdapterRegistrationGuard(cur realm, t *testing.T) {
	admin := testutils.TestAddress("cdp_admin")
	outsider := testutils.TestAddress("outsider")
	mockLP := &mockLPCustody{locked: map[uint64]address{}, yieldMap: map[uint64]int64{777: 2_000_000}}
	mockRouter := &mockPoolRouter{}

	// Uninitialized custodyAdmin must fail closed
	testing.SetRealm(testing.NewUserRealm(admin))
	if !trySetAdapters(cur, mockLP, mockRouter) {
		t.Fatalf("expected uninitialized SetCustodyAdapters to panic")
	}

	// Bootstrap admin
	testing.SetRealm(testing.NewUserRealm(admin))
	SetCustodyAdmin(cross(cur), admin)

	// Non-admin must be rejected
	testing.SetRealm(testing.NewUserRealm(outsider))
	if !trySetAdapters(cur, mockLP, mockRouter) {
		t.Fatalf("expected non-admin SetCustodyAdapters to panic")
	}

	// Admin succeeds
	testing.SetRealm(testing.NewUserRealm(admin))
	SetCustodyAdapters(cross(cur), mockLP, mockRouter)
	if lpCustodyAdapter == nil || poolRouterAdapter == nil {
		t.Fatalf("expected adapters to be registered")
	}
}

func TestCustodyLifecycleMockRouting(cur realm, t *testing.T) {
	admin := testutils.TestAddress("cdp_admin")
	owner := testutils.TestAddress("lp_owner")
	mockLP := &mockLPCustody{
		locked:   map[uint64]address{},
		yieldMap: map[uint64]int64{9001: 10_000_000},
	}
	mockRouter := &mockPoolRouter{}

	testing.SetRealm(testing.NewUserRealm(admin))
	SetCustodyAdmin(cross(cur), admin)
	SetCustodyAdapters(cross(cur), mockLP, mockRouter)

	if err := lpCustodyAdapter.LockPosition(cur, owner, "GNS/wugnot", 9001, -887220, 887220); err != nil {
		t.Fatalf("LockPosition failed: %v", err)
	}
	if mockLP.locked[9001] != owner {
		t.Fatalf("expected position 9001 locked to %s, got %s", owner, mockLP.locked[9001])
	}

	harvested, err := lpCustodyAdapter.HarvestRewards(cur, 9001)
	if err != nil || harvested != 10_000_000 {
		t.Fatalf("expected 10000000 harvested, got %d (err=%v)", harvested, err)
	}

	pcvSlice := harvested / 2
	if err := poolRouterAdapter.RouteReserve(cur, 1, pcvSlice, nil); err != nil {
		t.Fatalf("RouteReserve failed: %v", err)
	}
	if mockRouter.routedTotal != 5_000_000 {
		t.Fatalf("expected 5000000 routed to pool router, got %d", mockRouter.routedTotal)
	}

	if err := lpCustodyAdapter.ReleasePosition(cur, owner, 9001); err != nil {
		t.Fatalf("ReleasePosition failed: %v", err)
	}
	if mockLP.locked[9001] != owner {
		t.Fatalf("expected position 9001 released to %s", owner)
	}
}

func TestComputeEvenSplitRoundingAndBounds(t *testing.T) {
	// Even split
	even := ComputeEvenSplit("ugns", 1_000_000)
	if even.TotalHarvested != 1_000_000 || even.RepayAmount != 500_000 || even.ReserveAmount != 500_000 {
		t.Fatalf("unexpected even split: %+v", even)
	}

	// Odd split: conservation holds, remainder stays in reserve
	odd := ComputeEvenSplit("ugnot", 1_000_001)
	if odd.RepayAmount != 500_000 || odd.ReserveAmount != 500_001 {
		t.Fatalf("unexpected odd split: %+v", odd)
	}
	if odd.RepayAmount+odd.ReserveAmount != odd.TotalHarvested {
		t.Fatalf("conservation mismatch: %+v", odd)
	}

	// Zero and negative harvests clamp cleanly to zero
	for _, amt := range []int64{0, -1, -500_000} {
		got := ComputeEvenSplit("uixc", amt)
		if got.TotalHarvested != 0 || got.RepayAmount != 0 || got.ReserveAmount != 0 {
			t.Fatalf("expected zeroed split for %d, got %+v", amt, got)
		}
	}
}

func TestComputeEvenSplitRoundingAndBounds(t *testing.T) {
	even := ComputeEvenSplit("ugns", 1_000_000)
	if even.TotalHarvested != 1_000_000 || even.RepayAmount != 500_000 || even.ReserveAmount != 500_000 {
		t.Fatalf("unexpected even split: %+v", even)
	}

	// Odd amount: conservation holds, remainder stays in reserve
	odd := ComputeEvenSplit("ugnot", 1_000_001)
	if odd.RepayAmount != 500_000 || odd.ReserveAmount != 500_001 {
		t.Fatalf("unexpected odd split: %+v", odd)
	}
	if odd.RepayAmount+odd.ReserveAmount != odd.TotalHarvested {
		t.Fatalf("conservation mismatch: %+v", odd)
	}

	// Zero and negative harvests clamp cleanly to zero
	for _, amt := range []int64{0, -1, -500_000} {
		got := ComputeEvenSplit("uixc", amt)
		if got.TotalHarvested != 0 || got.RepayAmount != 0 || got.ReserveAmount != 0 {
			t.Fatalf("expected zeroed split for %d, got %+v", amt, got)
		}
	}
}

func TestReserveWaterfallAndUnwindModes(t *testing.T) {
	basePolicy := ReserveWaterfallPolicy{
		Mode:                UnwindNormal,
		EpochBlocks:         1000,
		MaxEpochDrawBps:     2000, // 20% of 1,000,000 = 200,000 per epoch
		ThrottleDrawBps:     500,  // 5%  of 1,000,000 = 50,000 per epoch
		MaxSingleDraw:       150_000,
		CooldownBlocks:      10,
		FalloutSleeveCap:    80_000,
		AllowGRC20Liquidate: true,
	}

	assertConservation := func(label string, req ReserveDrawRequest, dec ReserveDrawDecision) {
		if dec.Allowed+dec.Queued+dec.Rejected != req.Requested {
			t.Fatalf("%s: conservation failed: allowed=%d queued=%d rejected=%d req=%d",
				label, dec.Allowed, dec.Queued, dec.Rejected, req.Requested)
		}
	}

	// 1. Normal mode: full fill inside caps, GRC20 liquidation allowed
	reqNormal := ReserveDrawRequest{
		Requested:           100_000,
		ReserveBalance:      1_000_000,
		BlocksSinceLastDraw: 20,
	}
	decNormal := EvaluateReserveDraw(basePolicy, reqNormal)
	assertConservation("normal", reqNormal, decNormal)
	if decNormal.Allowed != 100_000 || decNormal.Queued != 0 || !decNormal.LiquidateGRC20 {
		t.Fatalf("unexpected normal decision: %+v", decNormal)
	}

	// 2. Cooldown active: entire draw queued
	reqCooldown := reqNormal
	reqCooldown.BlocksSinceLastDraw = 4
	decCooldown := EvaluateReserveDraw(basePolicy, reqCooldown)
	assertConservation("cooldown", reqCooldown, decCooldown)
	if decCooldown.Allowed != 0 || decCooldown.Queued != 100_000 || decCooldown.Reason != "cooldown_active" {
		t.Fatalf("unexpected cooldown decision: %+v", decCooldown)
	}

	// 3. Throttled mode: capped at 5% (50,000), remainder queued, GRC20 liquidation forced off
	throttledPolicy := basePolicy
	throttledPolicy.Mode = UnwindThrottle
	decThrottled := EvaluateReserveDraw(throttledPolicy, reqNormal)
	assertConservation("throttled", reqNormal, decThrottled)
	if decThrottled.Allowed != 50_000 || decThrottled.Queued != 50_000 || decThrottled.LiquidateGRC20 {
		t.Fatalf("unexpected throttled decision: %+v", decThrottled)
	}

	// 4. Queued bank-run mode (pro-rata): 400k total demand vs 200k epoch budget -> 50% fill
	queuePolicy := basePolicy
	queuePolicy.Mode = UnwindQueue
	reqBankRun := ReserveDrawRequest{
		Requested:           100_000,
		ReserveBalance:      1_000_000,
		BlocksSinceLastDraw: 20,
		TotalQueuedClaims:   400_000,
	}
	decQueue := EvaluateReserveDraw(queuePolicy, reqBankRun)
	assertConservation("bank_run_queue", reqBankRun, decQueue)
	if decQueue.Allowed != 50_000 || decQueue.Queued != 50_000 || decQueue.LiquidateGRC20 {
		t.Fatalf("unexpected queue decision: %+v", decQueue)
	}

	// 5. Post-IBC fallout sleeve isolation: capped at remaining FalloutSleeveCap (80k - 60k = 20k)
	reqFallout := ReserveDrawRequest{
		Requested:           100_000,
		ReserveBalance:      1_000_000,
		FalloutDrawnSoFar:   60_000,
		IsFalloutSleeve:     true,
		BlocksSinceLastDraw: 20,
	}
	decFallout := EvaluateReserveDraw(basePolicy, reqFallout)
	assertConservation("fallout", reqFallout, decFallout)
	if decFallout.Allowed != 20_000 || decFallout.Queued != 80_000 {
		t.Fatalf("unexpected fallout decision: %+v", decFallout)
	}

	// 6. Frozen emergency halt: rejects full claim
	frozenPolicy := basePolicy
	frozenPolicy.Mode = UnwindFrozen
	decFrozen := EvaluateReserveDraw(frozenPolicy, reqNormal)
	assertConservation("frozen", reqNormal, decFrozen)
	if decFrozen.Allowed != 0 || decFrozen.Rejected != 100_000 || decFrozen.LiquidateGRC20 {
		t.Fatalf("unexpected frozen decision: %+v", decFrozen)
	}
}
