package idox_cdp

import (
	"strconv"

	gnspos "gno.land/r/gnoswap/position"
	gnsstaker "gno.land/r/gnoswap/staker"
)

// GnoSwapStakerAdapter wraps r/gnoswap/staker proxy entrypoints behind LPCustodyAdapter.
// Note: StakeToken/UnStakeToken/CollectReward operate on the caller's staked positionID;
// verify realm-custody/approval rules on onyx-1 before wiring into live vaults.
type GnoSwapStakerAdapter struct {
	RealmAddr address
	Referrer  string
}

func (a *GnoSwapStakerAdapter) LockPosition(
	cur realm,
	owner address,
	pair string,
	positionID uint64,
	tickLower, tickUpper int32,
) error {
	posOwner, err := gnspos.GetPositionOwner(positionID)
	if err != nil {
		return err
	}
	if posOwner != owner && posOwner != a.RealmAddr {
		panic("position not owned by caller or CDP custody realm")
	}
	tLow, tHigh, err := gnspos.GetPositionTicks(positionID)
	if err != nil {
		return err
	}
	if tLow != tickLower || tHigh != tickUpper {
		panic("position ticks do not match expected full-range bounds")
	}
	_ = pair
	_ = gnsstaker.StakeToken(cross(cur), positionID, a.Referrer)
	return nil
}

func (a *GnoSwapStakerAdapter) HarvestRewards(cur realm, positionID uint64) (int64, error) {
	_, _, internalRewards, externalRewards := gnsstaker.CollectReward(cross(cur), positionID)
	var total int64
	for _, amt := range internalRewards {
		total += amt
	}
	for _, amt := range externalRewards {
		total += amt
	}
	return total, nil
}

func (a *GnoSwapStakerAdapter) ReleasePosition(cur realm, to address, positionID uint64) error {
	burned, err := gnspos.IsBurned(positionID)
	if err != nil {
		return err
	}
	if burned {
		panic("cannot release burned LP position")
	}
	_ = to
	_ = gnsstaker.UnStakeToken(cross(cur), positionID)
	return nil
}

var _ LPCustodyAdapter = (*GnoSwapStakerAdapter)(nil)
var _ = strconv.FormatUint
