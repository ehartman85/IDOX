package idox_cdp

import (
	"errors"

	gnspool "gno.land/r/gnoswap/pool"
)

const (
	WugnotTokenKey       = "gno.land/r/gnoland/wugnot.wugnot"
	DefaultTWAPWindowSec = uint32(600) // 10-minute native GnoSwap TWAP window
	MinNativeCardinality = uint16(8)   // Minimum observation slots required to trust OracleConsult
)

// GnoSwapPoolTickReader bridges r/gnoswap/pool spot ticks and caches immutable
// token0/token1 orientation per poolPath to minimize cross-realm gas.
type GnoSwapPoolTickReader struct {
	QuoteTokenKey string          // defaults to WugnotTokenKey
	orientCache   map[string]bool // poolPath -> quoteIsToken0 (immutable once pool exists)
}

var _ GnoSwapPoolReader = (*GnoSwapPoolTickReader)(nil)

func (r *GnoSwapPoolTickReader) quoteKey() string {
	if r.QuoteTokenKey != "" {
		return r.QuoteTokenKey
	}
	return WugnotTokenKey
}

func (r *GnoSwapPoolTickReader) GetSpotTick(poolPath string) (int32, error) {
	if r.orientCache == nil {
		r.orientCache = map[string]bool{}
	}
	if _, known := r.orientCache[poolPath]; !known {
		if !gnspool.ExistsPoolPath(poolPath) {
			return 0, errors.New("gnoswap pool path does not exist")
		}
	}
	return gnspool.GetSlot0Tick(poolPath)
}

func (r *GnoSwapPoolTickReader) IsQuoteToken0(poolPath string) (bool, error) {
	if r.orientCache == nil {
		r.orientCache = map[string]bool{}
	}
	if isT0, known := r.orientCache[poolPath]; known {
		return isT0, nil
	}
	if !gnspool.ExistsPoolPath(poolPath) {
		return false, errors.New("gnoswap pool path does not exist")
	}
	q := r.quoteKey()
	t0, err := gnspool.GetToken0Path(poolPath)
	if err != nil {
		return false, err
	}
	if t0 == q {
		r.orientCache[poolPath] = true
		return true, nil
	}
	t1, err := gnspool.GetToken1Path(poolPath)
	if err != nil {
		return false, err
	}
	if t1 == q {
		r.orientCache[poolPath] = false
		return false, nil
	}
	return false, errors.New("pool does not contain quote token (" + q + ")")
}

// GnoSwapHybridTWAPOracle uses r/gnoswap/pool.OracleConsult when native
// ObservationCardinality >= MinNativeCardinality, and falls back to the
// ring buffer using the already-fetched Slot0 tick (1 cross-realm call steady state).
type GnoSwapHybridTWAPOracle struct {
	QuoteTokenKey string
	WindowSec     uint32
	Fallback      *GnoSwapTWAPOracle
	reader        *GnoSwapPoolTickReader
}

var _ LPPriceOracle = (*GnoSwapHybridTWAPOracle)(nil)

func NewGnoSwapHybridTWAPOracle(windowSec uint32) *GnoSwapHybridTWAPOracle {
	if windowSec == 0 {
		windowSec = DefaultTWAPWindowSec
	}
	reader := &GnoSwapPoolTickReader{
		QuoteTokenKey: WugnotTokenKey,
		orientCache:   map[string]bool{},
	}
	return &GnoSwapHybridTWAPOracle{
		QuoteTokenKey: WugnotTokenKey,
		WindowSec:     windowSec,
		Fallback:      NewGnoSwapTWAPOracle(reader),
		reader:        reader,
	}
}

func (o *GnoSwapHybridTWAPOracle) ValueFullRangeLP(poolPath string, liquidity int64) (int64, error) {
	// Validates pool existence once and caches token0/token1 orientation permanently.
	quoteIsToken0, err := o.reader.IsQuoteToken0(poolPath)
	if err != nil {
		return 0, err
	}

	// Single cross-realm read for spot tick + observation cardinality.
	slot0 := gnspool.GetSlot0(poolPath)
	spotTick := slot0.Tick()

	var twapTick int32
	useFallback := slot0.ObservationCardinality() < MinNativeCardinality
	if !useFallback {
		nativeTick, _, consultErr := gnspool.OracleConsult(poolPath, o.WindowSec)
		if consultErr != nil {
			useFallback = true
		} else {
			drift := spotTick - nativeTick
			if drift < 0 {
				drift = -drift
			}
			if drift > MaxSpotDriftTick {
				return 0, errors.New("spot-vs-TWAP drift exceeded circuit breaker")
			}
			twapTick = nativeTick
		}
	}

	if useFallback {
		twapTick, err = o.Fallback.TWAPTickWithSpot(poolPath, spotTick)
		if err != nil {
			return 0, err
		}
	}

	effectiveTick := twapTick
	if quoteIsToken0 {
		effectiveTick = -twapTick
	}
	return ValueFullRangeAtTick(liquidity, effectiveTick)
}

func (o *GnoSwapHybridTWAPOracle) PokeTWAP(poolPath string) (bool, error) {
	return o.Fallback.PokeTWAP(poolPath)
}

// InitLiveGnoSwapOracle permanently locks GnoSwapHybridTWAPOracle via a CLI-friendly entrypoint.
func InitLiveGnoSwapOracle(cur realm, windowSec uint32) {
	LockAdapters(cur, nil, NewGnoSwapHybridTWAPOracle(windowSec))
}

// ValidatePoolFullRange confirms ticks match the exact full-range bounds for poolPath's fee tier.
func ValidatePoolFullRange(poolPath string, tickLower, tickUpper int32) error {
	spacing, err := gnspool.GetTickSpacing(poolPath)
	if err != nil {
		return err
	}
	minT, maxT, ok := FullRangeBoundsForSpacing(spacing)
	if !ok || tickLower != minT || tickUpper != maxT {
		return errors.New("ticks do not match full-range bounds for pool tick spacing")
	}
	return nil
}
