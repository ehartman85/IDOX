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

// ReserveWaterfallState tracks live reserve balances, epoch outflow budgets,
// cooldown heights, and fail-closed UnwindMode escalations across blocks.
type ReserveWaterfallState struct {
	Policy           ReserveWaterfallPolicy
	ReserveBalance   int64
	EpochStartHeight int64
	EpochDrawn       int64
	FalloutDrawn     int64
	LastDrawHeight   int64
	HasDrawn         bool
	TotalAllowed     int64
	TotalQueued      int64
	TotalRejected    int64
}

func NewReserveWaterfallState(policy ReserveWaterfallPolicy, initialBalance, startHeight int64) *ReserveWaterfallState {
	if initialBalance < 0 {
		initialBalance = 0
	}
	return &ReserveWaterfallState{
		Policy:           policy,
		ReserveBalance:   initialBalance,
		EpochStartHeight: startHeight,
	}
}

// DepositReserve credits reserve inflows (e.g. pcvInsuranceRes or fee splits).
func (s *ReserveWaterfallState) DepositReserve(amount int64) {
	if amount > 0 {
		s.ReserveBalance += amount
	}
}

// SetMode explicitly updates the UnwindMode (governance/admin recovery or freeze).
func (s *ReserveWaterfallState) SetMode(mode UnwindMode) {
	s.Policy.Mode = mode
}

// AdvanceBlock rolls the epoch window forward when EpochBlocks have elapsed.
// Fail-closed: an escalated UnwindMode never auto-relaxes without explicit SetMode.
func (s *ReserveWaterfallState) AdvanceBlock(currentHeight int64) {
	if s.Policy.EpochBlocks > 0 && currentHeight-s.EpochStartHeight >= s.Policy.EpochBlocks {
		s.EpochStartHeight = currentHeight
		s.EpochDrawn = 0
	}
}

// RequestDraw evaluates and applies a reserve draw at currentHeight.
// If queued epoch demand exceeds remaining epoch budget while in UnwindNormal
// or UnwindThrottle, it automatically escalates to UnwindQueue (disabling GRC20 dumps).
func (s *ReserveWaterfallState) RequestDraw(
	currentHeight int64,
	requested int64,
	isFalloutSleeve bool,
	totalQueuedClaims int64,
) ReserveDrawDecision {
	s.AdvanceBlock(currentHeight)

	blocksSinceLast := s.Policy.CooldownBlocks
	if s.HasDrawn {
		blocksSinceLast = currentHeight - s.LastDrawHeight
		if blocksSinceLast < 0 {
			blocksSinceLast = 0
		}
	}

	// Auto-escalate to pro-rata queue if aggregate demand exceeds remaining epoch capacity.
	if (s.Policy.Mode == UnwindNormal || s.Policy.Mode == UnwindThrottle) && totalQueuedClaims > 0 {
		capBps := s.Policy.MaxEpochDrawBps
		if s.Policy.Mode == UnwindThrottle {
			if s.Policy.ThrottleDrawBps > 0 {
				capBps = s.Policy.ThrottleDrawBps
			} else {
				capBps = capBps / 2
			}
		}
		epochRemaining := (s.ReserveBalance*capBps)/10000 - s.EpochDrawn
		if epochRemaining < 0 {
			epochRemaining = 0
		}
		if totalQueuedClaims > epochRemaining {
			s.Policy.Mode = UnwindQueue
		}
	}

	req := ReserveDrawRequest{
		Requested:           requested,
		ReserveBalance:      s.ReserveBalance,
		EpochDrawnSoFar:     s.EpochDrawn,
		FalloutDrawnSoFar:   s.FalloutDrawn,
		IsFalloutSleeve:     isFalloutSleeve,
		BlocksSinceLastDraw: blocksSinceLast,
		TotalQueuedClaims:   totalQueuedClaims,
	}

	dec := EvaluateReserveDraw(s.Policy, req)

	if dec.Allowed > 0 {
		s.ReserveBalance -= dec.Allowed
		s.EpochDrawn += dec.Allowed
		if isFalloutSleeve {
			s.FalloutDrawn += dec.Allowed
		}
		s.LastDrawHeight = currentHeight
		s.HasDrawn = true
	}
	s.TotalAllowed += dec.Allowed
	s.TotalQueued += dec.Queued
	s.TotalRejected += dec.Rejected

	return dec
}
