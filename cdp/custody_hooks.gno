package idox_cdp

import "chain"

// LPCustodyAdapter abstracts GnoSwap LP position custody (e.g., r/gnoswap/position/v1 + staker)
// so local tests can verify ownership & reward harvesting deterministically.
type LPCustodyAdapter interface {
	LockPosition(cur realm, owner address, pair string, positionID uint64, tickLower, tickUpper int32) error
	HarvestRewards(cur realm, positionID uint64) (int64, error)
	ReleasePosition(cur realm, to address, positionID uint64) error
}

// PoolRouterAdapter abstracts routing PCV / reserve / repayment slices into idox_pools.
type PoolRouterAdapter interface {
	RouteReserve(cur realm, poolID uint64, amount int64, coins chain.Coins) error
}

var (
	custodyAdmin      address
	lpCustodyAdapter  LPCustodyAdapter
	poolRouterAdapter PoolRouterAdapter
)

func SetCustodyAdmin(cur realm, admin address) {
	caller := cur.Previous().Address()
	if custodyAdmin != "" && caller != custodyAdmin {
		panic("unauthorized: only custody admin can rotate custody admin")
	}
	if admin == "" {
		panic("custody admin cannot be empty")
	}
	custodyAdmin = admin
}

func SetCustodyAdapters(cur realm, lp LPCustodyAdapter, router PoolRouterAdapter) {
	caller := cur.Previous().Address()
	if custodyAdmin == "" {
		panic("custody admin not initialized")
	}
	if caller != custodyAdmin {
		panic("unauthorized: only admin can set custody adapters")
	}
	lpCustodyAdapter = lp
	poolRouterAdapter = router
}
