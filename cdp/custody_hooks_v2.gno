package idox_cdp

import "chain"

// DenomSplit describes how a single harvested reward denom is divided at v2 migration.
type DenomSplit struct {
	Denom          string // e.g. "ugns", "uixc", "ugnot", or external incentive denom
	TotalHarvested int64
	RepayAmount    int64 // 50% target (or policy-configured debt-reduction slice)
	ReserveAmount  int64 // 50% target (or policy-configured PCV / reserve slice)
}

// PoolRouterAdapterV2 extends custody routing for multi-denom GnoSwap harvests
// and versioned reserve/router migration (e.g. v2 reserve realm or idox_pools).
type PoolRouterAdapterV2 interface {
	RouteHarvestSplits(
		cur realm,
		vaultID uint64,
		poolID uint64,
		splits []DenomSplit,
		attachedCoins chain.Coins,
	) error
}

// ComputeEvenSplit calculates the default 50/50 debt-repay and reserve/PCV split
// for any harvested reward denom, keeping rounding deterministic.
func ComputeEvenSplit(denom string, harvested int64) DenomSplit {
	if harvested <= 0 {
		return DenomSplit{Denom: denom}
	}
	repay := harvested / 2
	reserve := harvested - repay
	return DenomSplit{
		Denom:          denom,
		TotalHarvested: harvested,
		RepayAmount:    repay,
		ReserveAmount:  reserve,
	}
}
