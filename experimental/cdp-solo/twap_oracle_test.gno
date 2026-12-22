package idox_cdp

import "testing"

type mockPoolReader struct {
	ticks         map[string]int32
	quoteIsToken0 map[string]bool
}

func (m *mockPoolReader) GetSpotTick(poolPair string) (int32, error) {
	return m.ticks[poolPair], nil
}

func (m *mockPoolReader) IsQuoteToken0(poolPair string) (bool, error) {
	return m.quoteIsToken0[poolPair], nil
}

func TestSqrtRatioAtTickValuation(t *testing.T) {
	// Out-of-bounds ticks must fail closed
	if _, err := SqrtNegRatioAtTickQ63(900000); err == nil {
		t.Fatal("expected error for tick > FullRangeMaxTick")
	}
	if _, err := SqrtNegRatioAtTickQ63(-900000); err == nil {
		t.Fatal("expected error for tick < FullRangeMinTick")
	}

	// Build a mature oracle helper for tick exactness checks
	checkVal := func(tick int32, liq, minWant, maxWant int64) {
		h := int64(1000)
		reader := &mockPoolReader{ticks: map[string]int32{"GNS/wugnot": tick}}
		o := NewGnoSwapTWAPOracle(reader)
		o.heightFn = func() int64 { return h }

		for i := 0; i <= 11; i++ {
			if _, err := o.PokeTWAP("GNS/wugnot"); err != nil {
				t.Fatalf("PokeTWAP failed: %v", err)
			}
			h += MinSampleGapBlk
		}
		val, err := o.ValueFullRangeLP("GNS/wugnot", liq)
		if err != nil {
			t.Fatalf("ValueFullRangeLP(tick=%d) failed: %v", tick, err)
		}
		if val < minWant || val > maxWant {
			t.Fatalf("tick=%d: got val=%d, want in [%d, %d]", tick, val, minWant, maxWant)
		}
	}

	// tick = 0 -> P = 1.0 -> V = 2 * L = 200M exact
	checkVal(0, 100_000_000, 200_000_000, 200_000_000)
	// tick = 13863 -> P ~= 4.0, sqrt(P) ~= 2.0 -> V ~= 4 * L = 400M
	checkVal(13863, 100_000_000, 399_900_000, 400_100_000)
	// tick = -13863 -> P ~= 0.25, sqrt(P) ~= 0.5 -> V ~= 1 * L = 100M
	checkVal(-13863, 100_000_000, 99_950_000, 100_050_000)
}

func TestTWAPGuardsBurstStaleAndDrift(t *testing.T) {
	h := int64(5000)
	reader := &mockPoolReader{ticks: map[string]int32{"GNS/wugnot": 100}}
	o := NewGnoSwapTWAPOracle(reader)
	o.heightFn = func() int64 { return h }

	// 1. Cold oracle fails closed
	if _, err := o.TWAPTick("GNS/wugnot"); err == nil {
		t.Fatal("expected error on cold oracle")
	}

	// First observation accepted
	ok, err := o.PokeTWAP("GNS/wugnot")
	if err != nil || !ok {
		t.Fatalf("expected initial poke to succeed, ok=%v err=%v", ok, err)
	}

	// 2. Burst spam (< MinSampleGapBlk) must be ignored
	h += 10
	ok, err = o.PokeTWAP("GNS/wugnot")
	if err != nil || ok {
		t.Fatalf("expected burst poke to be ignored, ok=%v err=%v", ok, err)
	}

	// Immature window (< MinTWAPWindowBlk) still fails closed
	h += MinSampleGapBlk
	if _, err := o.PokeTWAP("GNS/wugnot"); err != nil {
		t.Fatalf("unexpected poke err: %v", err)
	}
	if _, err := o.TWAPTick("GNS/wugnot"); err == nil {
		t.Fatal("expected error while TWAP window < MinTWAPWindowBlk")
	}

	// 3. Mature window across 360 blocks: first half at tick 100, second half at tick 200
	h = 5000
	o = NewGnoSwapTWAPOracle(reader)
	o.heightFn = func() int64 { return h }

	reader.ticks["GNS/wugnot"] = 100
	_, _ = o.PokeTWAP("GNS/wugnot") // anchor at h=5000
	for i := 0; i < 6; i++ {
		h += MinSampleGapBlk // 5030..5180 (180 blocks at tick 100)
		_, _ = o.PokeTWAP("GNS/wugnot")
	}
	reader.ticks["GNS/wugnot"] = 200
	for i := 0; i < 6; i++ {
		h += MinSampleGapBlk // 5210..5360 (180 blocks at tick 200)
		_, _ = o.PokeTWAP("GNS/wugnot")
	}

	// Expected weighted avg over 300..360 blocks:
	// Walk back from 5360 stops at 5060 (span=300: 120 blks @ 100 + 180 blks @ 200 -> 160)
	gotTick, err := o.TWAPTick("GNS/wugnot")
	if err != nil {
		t.Fatalf("expected mature TWAP, got err: %v", err)
	}
	if gotTick != 160 {
		t.Fatalf("expected TWAP tick 160, got %d", gotTick)
	}

	// 4. Flash-loan spike: spot jumps +400 ticks (> MaxSpotDriftTick=300) -> circuit breaker trips
	reader.ticks["GNS/wugnot"] = 600
	if _, err := o.TWAPTick("GNS/wugnot"); err == nil {
		t.Fatal("expected spot-vs-TWAP circuit breaker error on flash spike")
	}

	// Restore normal spot, then test staleness (> MaxStalenessBlk)
	reader.ticks["GNS/wugnot"] = 200
	h += MaxStalenessBlk + 1
	if _, err := o.TWAPTick("GNS/wugnot"); err == nil {
		t.Fatal("expected staleness error when latest observation > MaxStalenessBlk")
	}
}

func TestToken0QuoteInversion(t *testing.T) {
	// wugnot:GNS pool has wugnot as token0 -> tick=+13863 (P=4 GNS/wugnot) means
	// value in wugnot is 2*L/sqrt(4) = 1*L = 100M (not 400M).
	h := int64(2000)
	pair := "gno.land/r/gnoland/wugnot.wugnot:gno.land/r/gnoswap/gns.GNS:3000"
	reader := &mockPoolReader{
		ticks:         map[string]int32{pair: 13863},
		quoteIsToken0: map[string]bool{pair: true},
	}
	o := NewGnoSwapTWAPOracle(reader)
	o.heightFn = func() int64 { return h }

	for i := 0; i <= 11; i++ {
		if _, err := o.PokeTWAP(pair); err != nil {
			t.Fatalf("PokeTWAP failed: %v", err)
		}
		h += MinSampleGapBlk
	}
	val, err := o.ValueFullRangeLP(pair, 100_000_000)
	if err != nil {
		t.Fatalf("ValueFullRangeLP failed: %v", err)
	}
	if val < 99_950_000 || val > 100_050_000 {
		t.Fatalf("expected ~100M wugnot value when wugnot is token0 at tick +13863, got %d", val)
	}
}
