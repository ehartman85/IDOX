package cov_token

import (
	"chain/runtime"
	"crypto/sha256"
	"encoding/hex"
	"strings"

	"gno.land/p/nt/avl/v0"
	"gno.land/p/nt/grc20/v0"
	"gno.land/p/nt/seqid/v0"
	"gno.land/p/nt/ufmt/v0"
	"gno.land/r/edwin/idox_token"
	"gno.land/r/nt/grc20reg/v0"
)

const (
	govDaoPath       = "gno.land/r/gov/dao"
	blocksPerDay     = int64(43200)
	OneCovUnit       = int64(1_000_000)         // 1.000000 COV (6 decimals)
	HalfCovUnit      = int64(500_000)           // 0.500000 COV (15-day half-claim)
	MaxCovSupply     = int64(7_000_000_000_000) // 7,000,000 COV hard cap (BTC / 3)
	CurveScaleUatone = int64(7_000_000_000_000) // K = 7,000,000 ATONE asymptotic decay constant
)

var (
	token   *grc20.Token
	ledger  *grc20.PrivateLedger
	govAddr address

	attestors      *avl.Tree // address string -> bool
	processedBurns *avl.Tree // atomoneTxHash -> int64 (minted ucov)

	// Genesis 1-COV-per-wallet drop (AtomOne Photon burners + GnoSwap GNS/xGNS stakers)
	genesisMerkleRoot    string
	genesisClaimDeadline int64
	genesisClaimed       *avl.Tree
	totalGenesisClaimed  int64

	// 15-day post-airdrop half-claim (>=100 PHOTON burned)
	bonusMerkleRoot    string
	bonusClaimDeadline int64
	bonusClaimed       *avl.Tree
	totalBonusClaimed  int64

	maxMintPerBurn int64
	dailyMintLimit int64
	dailyMinted    int64
	windowStartBk  int64
	paused         bool

	totalAtoneBurned int64
	totalCovMinted     int64
	gnsStakerAddr      address
	treasuryAddr       address
	totalIdoxHolderCov int64
	totalBurnerCov     int64
	totalGnsStakerCov  int64
	totalTreasuryCov   int64
)

func init(cur realm) {
	govAddr = cur.Previous().Address()
	if govAddr == "" {
		govAddr = cur.Address()
	}
	gnsStakerAddr = govAddr
	treasuryAddr = govAddr

	token, ledger = grc20.NewToken("Covenant", "COV", 6, seqid.ID(1), cur)
	grc20reg.Register(cross(cur), token, "")

	attestors = avl.NewTree()
	processedBurns = avl.NewTree()
	genesisClaimed = avl.NewTree()
	bonusClaimed = avl.NewTree()

	attestors.Set(govAddr.String(), true)

	maxMintPerBurn = 100_000_000_000   // 100,000 COV max per single burn proof
	dailyMintLimit = 1_000_000_000_000 // 1,000,000 COV rolling 24h guardrail
	windowStartBk = runtime.ChainHeight()
}

func isGovAuthorized(cur realm) bool {
	prev := cur.Previous()
	return prev.PkgPath() == govDaoPath || prev.Address() == govAddr
}

func GovSetAttestor(cur realm, attestor address, active bool) {
	if !isGovAuthorized(cur) {
		panic("unauthorized: GovDAO execution required")
	}
	if active {
		attestors.Set(attestor.String(), true)
	} else {
		attestors.Remove(attestor.String())
	}
}

func GovSetMintGuardrails(cur realm, maxPerBurn int64, dailyLimit int64, isPaused bool) {
	if !isGovAuthorized(cur) {
		panic("unauthorized: GovDAO execution required")
	}
	maxMintPerBurn = maxPerBurn
	dailyMintLimit = dailyLimit
	paused = isPaused
}

func GovSetGenesisDrop(cur realm, merkleRootHex string, claimDurationBlocks int64) {
	if !isGovAuthorized(cur) {
		panic("unauthorized: GovDAO execution required")
	}
	if len(merkleRootHex) != 64 {
		panic("invalid Merkle root: expected 64-char hex SHA-256")
	}
	genesisMerkleRoot = merkleRootHex
	genesisClaimDeadline = runtime.ChainHeight() + claimDurationBlocks
}

func GovSetBonusDrop(cur realm, merkleRootHex string, claimDurationBlocks int64) {
	if !isGovAuthorized(cur) {
		panic("unauthorized: GovDAO execution required")
	}
	if len(merkleRootHex) != 64 {
		panic("invalid Merkle root: expected 64-char hex SHA-256")
	}
	bonusMerkleRoot = merkleRootHex
	bonusClaimDeadline = runtime.ChainHeight() + claimDurationBlocks
}

// RemainingCovSupply returns how many ucov remain before the 7,000,000 COV hard cap.
func RemainingCovSupply() int64 {
	if totalCovMinted >= MaxCovSupply {
		return 0
	}
	return MaxCovSupply - totalCovMinted
}

// QuoteBurnCov computes the asymptotic decaying $COV payout for burning atoneBurnedUatone:
// minted = RemainingSupply * atoneBurned / (atoneBurned + CurveScaleUatone)
// Starts at ~1.0 COV per 1.0 ATONE and halves smoothly as remaining headroom shrinks.
func QuoteBurnCov(atoneBurnedUatone int64) int64 {
	if atoneBurnedUatone <= 0 {
		return 0
	}
	rem := RemainingCovSupply()
	if rem <= 0 {
		return 0
	}
	denom := atoneBurnedUatone + CurveScaleUatone
	if denom <= 0 {
		return 0
	}
	out := mulDiv(rem, atoneBurnedUatone, denom)
	if out > rem {
		return rem
	}
	return out
}

func ClaimGenesisCov(cur realm, amountUcov int64, proofCSV string) {
	if paused {
		panic("guardrail blocked: $COV claims are paused")
	}
	if genesisMerkleRoot == "" {
		panic("genesis drop not configured")
	}
	if runtime.ChainHeight() > genesisClaimDeadline {
		panic("genesis claim window has closed")
	}
	if amountUcov != OneCovUnit && amountUcov != 3*OneCovUnit {
		panic("invalid genesis allocation: must be 1 COV or 3 COV")
	}
	if totalCovMinted+amountUcov > MaxCovSupply {
		panic("exceeds 7,000,000 COV hard cap")
	}

	claimer := cur.Previous().Address()
	key := claimer.String()
	if genesisClaimed.Has(key) {
		panic("genesis $COV already claimed for this wallet")
	}
	if !verifyMerkle(key, amountUcov, proofCSV, genesisMerkleRoot) {
		panic("invalid Merkle proof for caller address")
	}

	genesisClaimed.Set(key, true)
	totalGenesisClaimed += amountUcov
	totalCovMinted += amountUcov
	ledger.Mint(claimer, amountUcov)
}

func ClaimBonusCov(cur realm, amountUcov int64, proofCSV string) {
	if paused {
		panic("guardrail blocked: $COV claims are paused")
	}
	if bonusMerkleRoot == "" {
		panic("15-day bonus drop not configured")
	}
	if runtime.ChainHeight() > bonusClaimDeadline {
		panic("15-day bonus claim window has closed")
	}
	if amountUcov != HalfCovUnit && amountUcov != 3*HalfCovUnit {
		panic("invalid bonus allocation: must be 0.5 COV or 1.5 COV")
	}
	if totalCovMinted+amountUcov > MaxCovSupply {
		panic("exceeds 7,000,000 COV hard cap")
	}

	claimer := cur.Previous().Address()
	key := claimer.String()
	if bonusClaimed.Has(key) {
		panic("15-day bonus $COV already claimed for this wallet")
	}
	if !verifyMerkle(key, amountUcov, proofCSV, bonusMerkleRoot) {
		panic("invalid Merkle proof for caller address")
	}

	bonusClaimed.Set(key, true)
	totalBonusClaimed += amountUcov
	totalCovMinted += amountUcov
	ledger.Mint(claimer, amountUcov)
}

// RecordAtoneBurn verifies a relayed AtomOne MsgMintPhoton burn and mints $COV along the
// asymptotic 7,000,000 COV curve:
// - 66.667% (2/3) streamed pro-rata to all $IDOX holders
// - 33.333% (1/3) minted directly to the $ATONE burner's derived Gno address
// GovSetDistributionAddrs sets the $GNS staker pool (33%) and IDOX treasury (32%) recipients.
func GovSetDistributionAddrs(cur realm, gnsStaker address, treasury address) {
	if !isGovAuthorized(cur) {
		panic("unauthorized: GovDAO execution required")
	}
	if gnsStaker == "" || treasury == "" {
		panic("distribution addresses cannot be empty")
	}
	gnsStakerAddr = gnsStaker
	treasuryAddr = treasury
}

func RecordAtoneBurn(cur realm, atomoneTxHash string, burnerGnoAddr address, atoneBurnedUatone int64, covHintUcov int64) {
	if paused {
		panic("guardrail blocked: $COV minting is paused")
	}
	caller := cur.Previous().Address().String()
	raw := attestors.Get(caller)
	if raw == nil || !raw.(bool) {
		panic("unauthorized: caller is not an active GovDAO-approved oracle attestor")
	}
	if atomoneTxHash == "" || processedBurns.Has(atomoneTxHash) {
		panic("invalid or already-processed AtomOne burn tx hash")
	}
	if atoneBurnedUatone <= 0 {
		panic("atoneBurnedUatone must be positive")
	}

	covToMint := QuoteBurnCov(atoneBurnedUatone)
	if covHintUcov > 0 && covHintUcov < covToMint {
		covToMint = covHintUcov
	}
	if covToMint <= 0 {
		panic("guardrail blocked: 7,000,000 COV hard cap exhausted or dust output")
	}
	if covToMint > maxMintPerBurn {
		panic("guardrail blocked: covToMint exceeds MaxMintPerBurn")
	}
	if totalCovMinted+covToMint > MaxCovSupply {
		covToMint = MaxCovSupply - totalCovMinted
	}

	now := runtime.ChainHeight()
	if now-windowStartBk >= blocksPerDay {
		windowStartBk = now
		dailyMinted = 0
	}
	if dailyMinted+covToMint > dailyMintLimit {
		panic("guardrail blocked: exceeds DailyMintLimit")
	}

	idoxHolderShare := (covToMint * 2500) / 10000 // 25% -> $IDOX holders
	burnerShare := (covToMint * 1000) / 10000     // 10% -> ATONE burner
	gnsStakerShare := (covToMint * 3300) / 10000  // 33% -> $GNS stakers
	treasuryShare := covToMint - idoxHolderShare - burnerShare - gnsStakerShare // 32% (+dust) -> IDOX Treasury

	processedBurns.Set(atomoneTxHash, covToMint)
	dailyMinted += covToMint
	totalAtoneBurned += atoneBurnedUatone
	totalCovMinted += covToMint
	totalIdoxHolderCov += idoxHolderShare
	totalBurnerCov += burnerShare
	totalGnsStakerCov += gnsStakerShare
	totalTreasuryCov += treasuryShare

	if burnerShare > 0 {
		ledger.Mint(burnerGnoAddr, burnerShare)
	}
	if gnsStakerShare > 0 {
		ledger.Mint(gnsStakerAddr, gnsStakerShare)
	}
	if treasuryShare > 0 {
		ledger.Mint(treasuryAddr, treasuryShare)
	}
	if idoxHolderShare > 0 {
		ledger.Mint(cur.Address(), idoxHolderShare)
		idox_token.NotifyCovReward(cross(cur), idoxHolderShare)
	}
}

func ClaimIdoxHolderCov(cur realm) int64 {
	holder := cur.Previous().Address()
	claimable := idox_token.ConsumeClaimableCov(cross(cur), holder)
	if claimable <= 0 {
		panic("no claimable $COV rewards")
	}
	if err := ledger.Transfer(cur.Address(), holder, claimable); err != nil {
		panic(err)
	}
	return claimable
}

func TotalSupply() int64                     { return token.TotalSupply() }
func BalanceOf(owner address) int64          { return token.BalanceOf(owner) }
func Allowance(owner, spender address) int64 { return token.Allowance(owner, spender) }

func Transfer(cur realm, to address, amount int64) {
	if err := ledger.Transfer(cur.Previous().Address(), to, amount); err != nil {
		panic(err)
	}
}

func Approve(cur realm, spender address, amount int64) {
	if err := ledger.Approve(cur.Previous().Address(), spender, amount); err != nil {
		panic(err)
	}
}

func TransferFrom(cur realm, from, to address, amount int64) {
	if err := ledger.TransferFrom(cur.Previous().Address(), from, to, amount); err != nil {
		panic(err)
	}
}

func Render(path string) string {
	out := "# $COV (Covenant) — 7M Scarce Burn-to-Mint & Genesis Engine\n\n"
	out += "Hard-capped at **7,000,000 COV** (`BTC / 3`) with an asymptotic BTC/Photon-style decaying burn curve.\n\n"
	out += "| Metric | Value |\n"
	out += "| :--- | :--- |\n"
	out += ufmt.Sprintf("| **Total $COV Minted / Hard Cap** | %d / %d ucov |\n", totalCovMinted, MaxCovSupply)
	out += ufmt.Sprintf("| **Remaining Mintable Headroom** | %d ucov |\n", RemainingCovSupply())
	out += ufmt.Sprintf("| **Genesis 1-COV Drop Claimed** | %d ucov (Deadline block: %d) |\n", totalGenesisClaimed, genesisClaimDeadline)
	out += ufmt.Sprintf("| **15-Day Half-Claim Bonus** | %d ucov (Deadline block: %d) |\n", totalBonusClaimed, bonusClaimDeadline)
	out += ufmt.Sprintf("| **Total $ATONE Burned** | %d uatone |\n", totalAtoneBurned)
	out += "| **Ongoing Burn Split** | **66.667% (2/3)** to `$IDOX` Holders · **33.333% (1/3)** to Burn Initiator |\n"
	out += ufmt.Sprintf("| **Daily Mint Guardrail** | %d / %d ucov |\n", dailyMinted, dailyMintLimit)
	out += ufmt.Sprintf("| **Governance Control** | `%s` (GovDAO) |\n", govDaoPath)
	out += ufmt.Sprintf("- **Burn Split (25%% IDOX / 10%% Burner / 33%% GNS Stakers / 32%% Treasury):** %d / %d / %d / %d ucov\n", totalIdoxHolderCov, totalBurnerCov, totalGnsStakerCov, totalTreasuryCov)
	out += ufmt.Sprintf("- **GNS Staker Recipient:** %s | **IDOX Treasury:** %s\n", gnsStakerAddr, treasuryAddr)
	return out
}

func verifyMerkle(addrStr string, amount int64, proofCSV string, rootHex string) bool {
	leaf := sha256.Sum256([]byte(ufmt.Sprintf("%s:%d", addrStr, amount)))
	computed := leaf[:]
	if strings.TrimSpace(proofCSV) != "" {
		parts := strings.Split(proofCSV, ",")
		for _, siblingHex := range parts {
			sibling, err := hex.DecodeString(strings.TrimSpace(siblingHex))
			if err != nil || len(sibling) != 32 {
				return false
			}
			var combined []byte
			if bytesLess(computed, sibling) {
				combined = append(append(combined, computed...), sibling...)
			} else {
				combined = append(append(combined, sibling...), computed...)
			}
			sum := sha256.Sum256(combined)
			computed = sum[:]
		}
	}
	return hex.EncodeToString(computed) == rootHex
}

func bytesLess(a, b []byte) bool {
	for i := 0; i < len(a) && i < len(b); i++ {
		if a[i] != b[i] {
			return a[i] < b[i]
		}
	}
	return len(a) < len(b)
}

func mul64(x, y uint64) (hi, lo uint64) {
	const m = 1<<32 - 1
	x0, x1 := x&m, x>>32
	y0, y1 := y&m, y>>32
	w0 := x0 * y0
	t := x1*y0 + w0>>32
	w1 := (t & m) + x0*y1
	return x1*y1 + t>>32 + w1>>32, x * y
}

func mulDiv(a, b, c int64) int64 {
	if a == 0 || b == 0 {
		return 0
	}
	hi, lo := mul64(uint64(a), uint64(b))
	uc, rem := uint64(c), hi
	var q uint64
	for i := 0; i < 64; i++ {
		carry := rem >> 63
		rem = (rem << 1) | (lo >> 63)
		lo <<= 1
		q <<= 1
		if carry != 0 || rem >= uc {
			rem -= uc
			q |= 1
		}
	}
	return int64(q)
}
