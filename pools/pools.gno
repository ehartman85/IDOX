package idox_pools

import (
	"chain"
	"chain/banker"
	"chain/runtime"
	"strconv"

	"gno.land/p/nt/avl/v0"
	"gno.land/p/nt/ufmt/v0"
)

func CreateContractPool(
	cur realm,
	title string,
	locationID string,
	docRef string,
	loanClass string,
	contractor address,
	baseBudget int64,
	contingencyBps int64,
	seniorTarget int64,
	juniorTarget int64,
	seniorYieldBps int64,
	juniorYieldBps int64,
	minSeedTotal int64,
	seedWindowBlocks int64,
	maxSinglePayout int64,
	cooldownBlocks int64,
	milestoneTitles []string,
	requiredBadges []string,
	allocations []int64,
) uint64 {
	if baseBudget <= 0 || len(milestoneTitles) == 0 {
		panic("invalid contract budget or milestones")
	}
	if len(milestoneTitles) != len(requiredBadges) || len(milestoneTitles) != len(allocations) {
		panic("milestone slice length mismatch")
	}
	if contingencyBps < 0 || contingencyBps > 2500 {
		panic("contingencyBps must be between 0 and 2500")
	}

	var allocSum int64
	milestones := make([]*Milestone, len(milestoneTitles))
	for i := range milestoneTitles {
		if allocations[i] <= 0 {
			panic("milestone allocation must be positive")
		}
		allocSum += allocations[i]
		milestones[i] = &Milestone{
			ID:            i,
			Title:         milestoneTitles[i],
			RequiredBadge: requiredBadges[i],
			Allocation:    allocations[i],
		}
	}
	if allocSum != baseBudget {
		panic("milestone allocations must sum to baseBudget")
	}

	contingencyCap := (baseBudget * contingencyBps) / 10000
	targetTotal := seniorTarget + juniorTarget
	if targetTotal != baseBudget+contingencyCap {
		panic("seniorTarget + juniorTarget must equal baseBudget + contingencyCap")
	}
	if minSeedTotal <= 0 || minSeedTotal > targetTotal {
		panic("invalid minSeedTotal")
	}

	now := runtime.ChainHeight()
	id := poolSeq.Next()
	p := &Pool{
		ID:     uint64(id),
		Status: StatusSeeding,
		Terms: CoreTerms{
			Title:             title,
			LocationID:        locationID,
			DocRef:            docRef,
			LoanClass:         loanClass,
			Sponsor:           cur.Previous().Address(),
			Contractor:        contractor,
			BaseBudget:        baseBudget,
			ContingencyCap:    contingencyCap,
			SeniorTarget:      seniorTarget,
			JuniorTarget:      juniorTarget,
			SeniorYieldBps:    seniorYieldBps,
			JuniorYieldBps:    juniorYieldBps,
			MinSeedTotal:      minSeedTotal,
			SeedDeadlineBlock: now + seedWindowBlocks,
			MaxSinglePayout:   maxSinglePayout,
			CooldownBlocks:    cooldownBlocks,
		},
		SeniorShares: avl.NewTree(),
		JuniorShares: avl.NewTree(),
		Claimed:      avl.NewTree(),
		Milestones:   milestones,
		CreatedBlock: now,
	}

	pools.Set(id.String(), p)
	chain.Emit(
		"pool_created",
		"pool_id", strconv.FormatUint(p.ID, 10),
		"loan_class", loanClass,
		"location_id", locationID,
		"target_ugnot", strconv.FormatInt(targetTotal, 10),
	)
	return p.ID
}

func SeedPool(cur realm, poolID uint64, tranche Tranche, amount int64) {
	p := getPool(poolID)
	if p.Status != StatusSeeding {
		panic("pool is not open for seeding")
	}
	if runtime.ChainHeight() > p.Terms.SeedDeadlineBlock {
		panic("seeding deadline passed")
	}
	if amount <= 0 {
		panic("seed amount must be positive")
	}

	lender := cur.Previous().Address().String()
	originBanker := banker.NewBanker(banker.BankerTypeOriginSend, cur)
	originBanker.SendCoins(cur.Address(), cur.Address(), chain.Coins{chain.NewCoin("ugnot", amount)})

	if tranche == TrancheSenior {
		if p.SeniorSeeded+amount > p.Terms.SeniorTarget {
			panic("exceeds senior tranche target")
		}
		p.SeniorSeeded += amount
		p.SeniorShares.Set(lender, getShare(p.SeniorShares, lender)+amount)
	} else {
		if p.JuniorSeeded+amount > p.Terms.JuniorTarget {
			panic("exceeds junior tranche target")
		}
		p.JuniorSeeded += amount
		p.JuniorShares.Set(lender, getShare(p.JuniorShares, lender)+amount)
	}

	chain.Emit(
		"pool_seeded",
		"pool_id", strconv.FormatUint(poolID, 10),
		"lender", lender,
		"tranche", strconv.Itoa(int(tranche)),
		"amount_ugnot", strconv.FormatInt(amount, 10),
	)
}

func FinalizeSeeding(cur realm, poolID uint64) {
	p := getPool(poolID)
	if p.Status != StatusSeeding {
		panic("pool is not in seeding state")
	}
	totalSeeded := p.SeniorSeeded + p.JuniorSeeded
	targetTotal := p.Terms.SeniorTarget + p.Terms.JuniorTarget

	if totalSeeded < p.Terms.MinSeedTotal {
		if runtime.ChainHeight() <= p.Terms.SeedDeadlineBlock {
			panic("minimum seed not reached yet")
		}
		p.Status = StatusCancelled
		chain.Emit("pool_cancelled", "pool_id", strconv.FormatUint(poolID, 10))
		return
	}

	if totalSeeded < targetTotal && runtime.ChainHeight() <= p.Terms.SeedDeadlineBlock {
		panic("seeding window still open until target is met")
	}

	p.Status = StatusActive
	chain.Emit(
		"pool_activated",
		"pool_id", strconv.FormatUint(poolID, 10),
		"total_seeded", strconv.FormatInt(totalSeeded, 10),
	)
}

func RefundSeed(cur realm, poolID uint64) {
	p := getPool(poolID)
	if p.Status != StatusCancelled {
		panic("refunds only allowed on cancelled pools")
	}
	lender := cur.Previous().Address()
	key := lender.String()
	if p.Claimed.Has(key) {
		panic("already refunded")
	}
	refund := getShare(p.SeniorShares, key) + getShare(p.JuniorShares, key)
	if refund <= 0 {
		panic("no seed balance to refund")
	}
	p.Claimed.Set(key, true)

	realmBanker := banker.NewBanker(banker.BankerTypeRealmSend, cur)
	realmBanker.SendCoins(cur.Address(), lender, chain.Coins{chain.NewCoin("ugnot", refund)})
}

func RequestChangeOrder(cur realm, poolID uint64, title string, requiredBadge string, amount int64, proofHash string) int {
	p := getPool(poolID)
	if p.Status != StatusActive {
		panic("pool must be active for change orders")
	}
	if cur.Previous().Address() != p.Terms.Contractor {
		panic("unauthorized: only contractor can request change order")
	}
	if amount <= 0 || proofHash == "" {
		panic("invalid change order parameters")
	}

	coID := len(p.ChangeOrders)
	p.ChangeOrders = append(p.ChangeOrders, &ChangeOrder{
		ID:            coID,
		Title:         title,
		RequiredBadge: requiredBadge,
		Amount:        amount,
		ProofHash:     proofHash,
		ProposedBlock: runtime.ChainHeight(),
	})

	chain.Emit(
		"change_order_requested",
		"pool_id", strconv.FormatUint(poolID, 10),
		"co_id", strconv.Itoa(coID),
		"amount_ugnot", strconv.FormatInt(amount, 10),
	)
	return coID
}

func ApproveChangeOrder(cur realm, poolID uint64, coID int, borrowerOverage int64) int {
	p := getPool(poolID)
	if p.Status != StatusActive {
		panic("pool must be active")
	}
	if cur.Previous().Address() != p.Terms.Sponsor {
		panic("unauthorized: only sponsor/borrower can approve change order")
	}
	if coID < 0 || coID >= len(p.ChangeOrders) {
		panic("invalid change order ID")
	}
	co := p.ChangeOrders[coID]
	if co.Approved {
		panic("change order already approved")
	}

	remainingContingency := p.Terms.ContingencyCap - p.ContingencyUsed
	if co.Amount > remainingContingency {
		neededOverage := co.Amount - remainingContingency
		if borrowerOverage < neededOverage {
			panic("exceeds contingency sleeve: borrower must fund overage out-of-pocket")
		}
		originBanker := banker.NewBanker(banker.BankerTypeOriginSend, cur)
		originBanker.SendCoins(cur.Address(), cur.Address(), chain.Coins{chain.NewCoin("ugnot", neededOverage)})
		co.BorrowerFunded = neededOverage
		p.ContingencyUsed += remainingContingency
	} else {
		p.ContingencyUsed += co.Amount
	}

	co.Approved = true
	mID := len(p.Milestones)
	p.Milestones = append(p.Milestones, &Milestone{
		ID:            mID,
		Title:         "CO: " + co.Title,
		RequiredBadge: co.RequiredBadge,
		Allocation:    co.Amount,
		FromChangeOrd: true,
	})

	chain.Emit(
		"change_order_approved",
		"pool_id", strconv.FormatUint(poolID, 10),
		"co_id", strconv.Itoa(coID),
		"milestone_id", strconv.Itoa(mID),
		"borrower_funded", strconv.FormatInt(co.BorrowerFunded, 10),
	)
	return mID
}

func RepayPool(cur realm, poolID uint64, amount int64) {
	p := getPool(poolID)
	if p.Status != StatusActive {
		panic("pool must be active to repay")
	}
	if amount <= 0 {
		panic("repayment must be positive")
	}

	originBanker := banker.NewBanker(banker.BankerTypeOriginSend, cur)
	originBanker.SendCoins(cur.Address(), cur.Address(), chain.Coins{chain.NewCoin("ugnot", amount)})

	p.RepaidTotal += amount
	p.Status = StatusClosed

	chain.Emit(
		"pool_closed",
		"pool_id", strconv.FormatUint(poolID, 10),
		"location_id", p.Terms.LocationID,
		"repaid_ugnot", strconv.FormatInt(p.RepaidTotal, 10),
	)
}

func ClaimLenderReturn(cur realm, poolID uint64) int64 {
	p := getPool(poolID)
	if p.Status != StatusClosed {
		panic("pool must be closed to claim returns")
	}
	lender := cur.Previous().Address()
	key := lender.String()
	if p.Claimed.Has(key) {
		panic("already claimed")
	}

	seniorDue := p.SeniorSeeded + (p.SeniorSeeded*p.Terms.SeniorYieldBps)/10000
	seniorPool := seniorDue
	if seniorPool > p.RepaidTotal {
		seniorPool = p.RepaidTotal
	}
	juniorPool := p.RepaidTotal - seniorPool

	var payout int64
	if sShare := getShare(p.SeniorShares, key); sShare > 0 && p.SeniorSeeded > 0 {
		payout += (seniorPool * sShare) / p.SeniorSeeded
	}
	if jShare := getShare(p.JuniorShares, key); jShare > 0 && p.JuniorSeeded > 0 {
		payout += (juniorPool * jShare) / p.JuniorSeeded
	}
	if payout <= 0 {
		panic("no claimable balance")
	}

	p.Claimed.Set(key, true)
	realmBanker := banker.NewBanker(banker.BankerTypeRealmSend, cur)
	realmBanker.SendCoins(cur.Address(), lender, chain.Coins{chain.NewCoin("ugnot", payout)})
	return payout
}

func Render(path string) string {
	out := "# Idox v2 — Contract-Driven Lending Pools\n\n"
	if pools.Size() == 0 {
		return out + "_No contract pools created yet._\n"
	}
	out += "| Pool | Class | Location | Status | Senior / Junior Seeded | Contingency Used | Change Orders |\n"
	out += "| :--- | :--- | :--- | :--- | :--- | :--- | :--- |\n"
	pools.Iterate("", "", func(_ string, val any) bool {
		p := val.(*Pool)
		st := "SEEDING"
		switch p.Status {
		case StatusActive:
			st = "ACTIVE"
		case StatusClosed:
			st = "CLOSED"
		case StatusCancelled:
			st = "CANCELLED"
		}
		out += ufmt.Sprintf("| #%d %s | `%s` | `%s` | **%s** | %d / %d ugnot | %d / %d | %d |\n",
			p.ID, p.Terms.Title, p.Terms.LoanClass, p.Terms.LocationID, st,
			p.SeniorSeeded, p.JuniorSeeded, p.ContingencyUsed, p.Terms.ContingencyCap, len(p.ChangeOrders))
		return false
	})
	return out
}
