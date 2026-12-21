package idox_cdp

// UnwindMode controls how reserve draws behave under normal vs. bank-run stress.
type UnwindMode uint8

const (
	UnwindNormal   UnwindMode = iota // Standard epoch & single-draw caps
	UnwindThrottle                   // Tightened epoch cap; no GRC20 market liquidation
	UnwindQueue                      // Pro-rata epoch settlement; no thin-book GRC20 dumps
	UnwindFrozen                     // Emergency halt pending GovDAO review
)

// ReserveWaterfallPolicy defines deterministic outflow and containment ceilings.
type ReserveWaterfallPolicy struct {
	Mode                UnwindMode
	EpochBlocks         int64
	MaxEpochDrawBps     int64 // e.g., 2000 = 20% of reserve per epoch
	ThrottleDrawBps     int64 // e.g., 500  = 5% of reserve per epoch in UnwindThrottle
	MaxSingleDraw       int64
	CooldownBlocks      int64
	FalloutSleeveCap    int64 // Hard ceiling for post-IBC bridged/distressed absorption
	AllowGRC20Liquidate bool  // Automatically forced false outside UnwindNormal
}

// ReserveDrawRequest captures a single claim against the insurance/reserve waterfall.
type ReserveDrawRequest struct {
	Requested           int64
	ReserveBalance      int64
	EpochDrawnSoFar     int64
	FalloutDrawnSoFar   int64
	IsFalloutSleeve     bool
	BlocksSinceLastDraw int64
	TotalQueuedClaims   int64 // Total epoch demand used for pro-rata fills in UnwindQueue
}

// ReserveDrawDecision preserves conservation: Allowed + Queued + Rejected == Requested.
type ReserveDrawDecision struct {
	Allowed        int64
	Queued         int64
	Rejected       int64
	EffectiveMode  UnwindMode
	LiquidateGRC20 bool
	Reason         string
}

func minInt64(a, b int64) int64 {
	if a < b {
		return a
	}
	return b
}

// EvaluateReserveDraw computes how much of a reserve claim can settle immediately,
// how much must be queued, and whether GRC20 liquidation is permitted.
func EvaluateReserveDraw(policy ReserveWaterfallPolicy, req ReserveDrawRequest) ReserveDrawDecision {
	if req.Requested <= 0 {
		return ReserveDrawDecision{EffectiveMode: policy.Mode, Reason: "non_positive_request"}
	}
	if policy.Mode == UnwindFrozen {
		return ReserveDrawDecision{
			Rejected:      req.Requested,
			EffectiveMode: UnwindFrozen,
			Reason:        "frozen",
		}
	}
	if req.ReserveBalance <= 0 {
		return ReserveDrawDecision{
			Queued:        req.Requested,
			EffectiveMode: policy.Mode,
			Reason:        "reserve_empty",
		}
	}
	if policy.CooldownBlocks > 0 && req.BlocksSinceLastDraw < policy.CooldownBlocks {
		return ReserveDrawDecision{
			Queued:        req.Requested,
			EffectiveMode: policy.Mode,
			Reason:        "cooldown_active",
		}
	}

	// Determine epoch outflow budget.
	capBps := policy.MaxEpochDrawBps
	if policy.Mode == UnwindThrottle {
		if policy.ThrottleDrawBps > 0 {
			capBps = policy.ThrottleDrawBps
		} else {
			capBps = capBps / 2
		}
	}
	epochBudget := (req.ReserveBalance * capBps) / 10000
	epochRemaining := epochBudget - req.EpochDrawnSoFar
	if epochRemaining < 0 {
		epochRemaining = 0
	}

	avail := minInt64(req.ReserveBalance, epochRemaining)
	reason := "normal_full"

	// Enforce post-IBC fallout sleeve isolation ceiling.
	if req.IsFalloutSleeve {
		falloutRemaining := policy.FalloutSleeveCap - req.FalloutDrawnSoFar
		if falloutRemaining < 0 {
			falloutRemaining = 0
		}
		if falloutRemaining < avail {
			avail = falloutRemaining
			reason = "fallout_cap_applied"
		}
	}

	// Bank-run pro-rata queue mode: never dump GRC20s into a thin book.
	if policy.Mode == UnwindQueue {
		if avail <= 0 {
			return ReserveDrawDecision{
				Queued:        req.Requested,
				EffectiveMode: UnwindQueue,
				Reason:        "epoch_cap_exhausted",
			}
		}
		allowed := req.Requested
		if req.TotalQueuedClaims > avail && req.TotalQueuedClaims > 0 {
			allowed = (req.Requested * avail) / req.TotalQueuedClaims
		} else if allowed > avail {
			allowed = avail
		}
		if policy.MaxSingleDraw > 0 && allowed > policy.MaxSingleDraw {
			allowed = policy.MaxSingleDraw
		}
		return ReserveDrawDecision{
			Allowed:        allowed,
			Queued:         req.Requested - allowed,
			EffectiveMode:  UnwindQueue,
			LiquidateGRC20: false,
			Reason:         "pro_rata_queued",
		}
	}

	// Normal or Throttled mode.
	allowed := minInt64(req.Requested, avail)
	if policy.MaxSingleDraw > 0 && allowed > policy.MaxSingleDraw {
		allowed = policy.MaxSingleDraw
	}
	queued := req.Requested - allowed

	if policy.Mode == UnwindThrottle {
		if queued > 0 {
			reason = "throttled_partial"
		} else {
			reason = "throttled_full"
		}
	} else if queued > 0 && reason == "normal_full" {
		reason = "cap_partial"
	}

	return ReserveDrawDecision{
		Allowed:        allowed,
		Queued:         queued,
		EffectiveMode:  policy.Mode,
		LiquidateGRC20: policy.AllowGRC20Liquidate && policy.Mode == UnwindNormal,
		Reason:         reason,
	}
}
