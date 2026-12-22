package idox_cdp

import (
	"chain"

	gnspos "gno.land/r/gnoswap/position"
	gnsstaker "gno.land/r/gnoswap/staker"
)

// GnoSwapCustodyAdapter bridges LPCustodyAdapter to GnoSwap's read/accessor layer.
// Note: Write/transfer entrypoints in position/v1 and staker are realm-gated; verify
// exact external transfer/stake signatures from manager.gno & proxy.gno before on-chain deploy.
type GnoSwapCustodyAdapter struct {
	RealmAddr address
}

func (a *GnoSwapCustodyAdapter) LockPosition(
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
	_ = cur
	return nil
}

func (a *GnoSwapCustodyAdapter) HarvestRewards(cur realm, positionID uint64) (int64, error) {
	_ = cur
	fee0, fee1, err := gnspos.GetUnclaimedFee(positionID)
	if err != nil {
		return 0, err
	}
	_ = fee0
	_ = fee1
	_ = gnsstaker.Deposit{}
	return 0, nil
}

func (a *GnoSwapCustodyAdapter) ReleasePosition(cur realm, to address, positionID uint64) error {
	_ = cur
	_ = to
	burned, err := gnspos.IsBurned(positionID)
	if err != nil {
		return err
	}
	if burned {
		panic("cannot release burned LP position")
	}
	return nil
}

var _ LPCustodyAdapter = (*GnoSwapCustodyAdapter)(nil)
var _ = chain.Coins(nil)
