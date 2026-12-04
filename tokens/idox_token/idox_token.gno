package idox_token

import (
	"chain/runtime"
	"crypto/sha256"
	"encoding/hex"
	"strings"

	"gno.land/p/nt/avl/v0"
	"gno.land/p/nt/grc20/v0"
	"gno.land/p/nt/seqid/v0"
	"gno.land/p/nt/ufmt/v0"
	"gno.land/r/nt/grc20reg/v0"
)

const (
	govDaoPath         = "gno.land/r/gov/dao"
	decimals           = 6
	unit               = int64(1_000_000)
	TotalCap           = int64(100_000_000) * unit // 100,000,000 IDOX initial cap (deflationary via Burn)
	BuilderShare       = int64(25_000_000) * unit  // 25% Multi-vertical operator & milestone rewards
	LpShare            = int64(20_000_000) * unit  // 20% GnoSwap liquidity & LP incentives
	TreasuryShare      = int64(20_000_000) * unit  // 20% GovDAO treasury & protocol operations
	TeamLinearShare    = int64(10_000_000) * unit  // 10% Dev team linear vesting (6m cliff + 30m stream)
	TeamMilestoneShare = int64(5_000_000) * unit   // 5%  Dev team shipping milestone bonus tranches
	AirdropShare       = int64(10_000_000) * unit  // 10% LP-gated community airdrop
	ReserveShare       = int64(10_000_000) * unit  // 10% Multi-vertical credit bootstrap, backstop & audits
	precision          = int64(1_000_000_000_000_000)
)

var (
	token   *grc20.Token
	ledger  *grc20.PrivateLedger
	govAddr address

	covRealmPath        string
	airdropRoot         string
	airdropDeadline     int64
	airdropClaimed      *avl.Tree // address string -> bool
	airdropClaimedTotal int64

	builderSpent  int64
	lpSpent       int64
	treasurySpent int64
	reserveSpent  int64

	// Development Team Vesting (10% linear + 5% milestone bonuses)
	teamBeneficiary         address
	teamVestStartBlock      int64
	teamCliffBlocks         int64
	teamDurationBlocks      int64
	teamLinearClaimed       int64
	teamMilestoneUnlocked   int64
	unlockedMilestoneLabels *avl.Tree // label -> bool

	totalBurned int64

	// O(1) Global Accumulator for 66.667% of minted $COV distributed to$IDOX holders
	covPerTokenStored   int64
	userCovPaid         *avl.Tree // address string -> int64
	covAccrued          *avl.Tree // address string -> int64
	totalCovDistributed int64
)

func init(cur realm) {
	govAddr = cur.Previous().Address()
	if govAddr == "" {
		govAddr = cur.Address()
	}

	token, ledger = grc20.NewToken("Idox", "IDOX", decimals, seqid.ID(1), cur)
	grc20reg.Register(cross(cur), token, "")

	userCovPaid = avl.NewTree()
	covAccrued = avl.NewTree()
	airdropClaimed = avl.NewTree()
	unlockedMilestoneLabels = avl.NewTree()

	realmAddr := cur.Address()
	total := BuilderShare + LpShare + TreasuryShare + TeamLinearShare + TeamMilestoneShare + AirdropShare + ReserveShare
	ledger.Mint(realmAddr, total)
	if token.TotalSupply() != TotalCap {
		panic("genesis supply mismatch")
	}
}

func isGovAuthorized(cur realm) bool {
	prev := cur.Previous()
	return prev.PkgPath() == govDaoPath || prev.Address() == govAddr
}

func GovSetCovRealm(cur realm, pkgPath string) {
	if !isGovAuthorized(cur) {
		panic("unauthorized: GovDAO execution required")
	}
	covRealmPath = pkgPath
}

func GovSetAirdropMerkleRoot(cur realm, root string) {
	if !isGovAuthorized(cur) {
		panic("unauthorized: GovDAO execution required")
	}
	airdropRoot = root
}

func GovSetAirdropWindow(cur realm, rootHex string, claimDurationBlocks int64) {
	if !isGovAuthorized(cur) {
		panic("unauthorized: GovDAO execution required")
	}
	if len(rootHex) != 64 {
		panic("invalid Merkle root: expected 64-char hex SHA-256")
	}
	airdropRoot = rootHex
	airdropDeadline = runtime.ChainHeight() + claimDurationBlocks
}

func GovRenounceBootstrap(cur realm) {
	if !isGovAuthorized(cur) {
		panic("unauthorized: GovDAO execution required")
	}
	govAddr = ""
}

// GovConfigureTeamVesting sets the dev team recipient, cliff, and linear vesting duration in blocks.
func GovConfigureTeamVesting(cur realm, beneficiary address, cliffBlocks int64, durationBlocks int64) {
	if !isGovAuthorized(cur) {
		panic("unauthorized: GovDAO execution required")
	}
	if beneficiary == "" || cliffBlocks < 0 || durationBlocks <= 0 {
		panic("invalid team vesting parameters")
	}
	teamBeneficiary = beneficiary
	teamVestStartBlock = runtime.ChainHeight()
	teamCliffBlocks = cliffBlocks
	teamDurationBlocks = durationBlocks
}

// VestedTeamLinear returns how much of the 10,000,000 IDOX linear team grant is vested at current height.
func VestedTeamLinear() int64 {
	if teamBeneficiary == "" || teamDurationBlocks <= 0 {
		return 0
	}
	now := runtime.ChainHeight()
	if now < teamVestStartBlock+teamCliffBlocks {
		return 0
	}
	elapsed := now - (teamVestStartBlock + teamCliffBlocks)
	if elapsed >= teamDurationBlocks {
		return TeamLinearShare
	}
	return mulDiv(TeamLinearShare, elapsed, teamDurationBlocks)
}

// ClaimTeamLinear transfers vested linear dev team tokens to teamBeneficiary.
func ClaimTeamLinear(cur realm) int64 {
	if teamBeneficiary == "" {
		panic("team vesting not configured")
	}
	caller := cur.Previous().Address()
	if caller != teamBeneficiary && !isGovAuthorized(cur) {
		panic("unauthorized: only team beneficiary or GovDAO can claim")
	}
	vested := VestedTeamLinear()
	claimable := vested - teamLinearClaimed
	if claimable <= 0 {
		panic("no vested team tokens available")
	}
	teamLinearClaimed += claimable
	realmAddr := cur.Address()
	updateReward(realmAddr)
	updateReward(teamBeneficiary)
	if err := ledger.Transfer(realmAddr, teamBeneficiary, claimable); err != nil {
		panic(err)
	}
	return claimable
}

// GovUnlockTeamMilestone releases a shipping milestone bonus tranche from the 5,000,000 IDOX bonus pool.
func GovUnlockTeamMilestone(cur realm, milestoneLabel string, amountUidox int64) {
	if !isGovAuthorized(cur) {
		panic("unauthorized: GovDAO execution required")
	}
	if teamBeneficiary == "" {
		panic("team beneficiary not configured")
	}
	if milestoneLabel == "" || unlockedMilestoneLabels.Has(milestoneLabel) {
		panic("invalid or already-unlocked milestone label")
	}
	if amountUidox <= 0 || teamMilestoneUnlocked+amountUidox > TeamMilestoneShare {
		panic("exceeds 5% team milestone bonus cap")
	}
	unlockedMilestoneLabels.Set(milestoneLabel, true)
	teamMilestoneUnlocked += amountUidox
	realmAddr := cur.Address()
	updateReward(realmAddr)
	updateReward(teamBeneficiary)
	if err := ledger.Transfer(realmAddr, teamBeneficiary, amountUidox); err != nil {
		panic(err)
	}
}

func ClaimAirdrop(cur realm, amountUidox int64, proofCSV string) {
	if airdropRoot == "" {
		panic("airdrop not configured")
	}
	if airdropDeadline > 0 && runtime.ChainHeight() > airdropDeadline {
		panic("airdrop claim window has closed")
	}
	if amountUidox <= 0 || airdropClaimedTotal+amountUidox > AirdropShare {
		panic("invalid amount or exceeds 10% airdrop pool")
	}
	claimer := cur.Previous().Address()
	key := claimer.String()
	if airdropClaimed.Has(key) {
		panic("airdrop already claimed for this wallet")
	}
	if !verifyMerkle(key, amountUidox, proofCSV, airdropRoot) {
		panic("invalid Merkle proof for caller address")
	}
	airdropClaimed.Set(key, true)
	airdropClaimedTotal += amountUidox
	realmAddr := cur.Address()
	updateReward(realmAddr)
	updateReward(claimer)
	if err := ledger.Transfer(realmAddr, claimer, amountUidox); err != nil {
		panic(err)
	}
}

func GovClawbackUnclaimedAirdrop(cur realm, to address) {
	if !isGovAuthorized(cur) {
		panic("unauthorized: GovDAO execution required")
	}
	if airdropDeadline == 0 || runtime.ChainHeight() <= airdropDeadline {
		panic("airdrop claim window still active")
	}
	remaining := AirdropShare - airdropClaimedTotal
	if remaining <= 0 {
		panic("no unclaimed airdrop balance")
	}
	airdropClaimedTotal = AirdropShare
	realmAddr := cur.Address()
	updateReward(realmAddr)
	updateReward(to)
	if err := ledger.Transfer(realmAddr, to, remaining); err != nil {
		panic(err)
	}
}

func GovDistribute(cur realm, bucket string, to address, amountUidox int64) {
	if !isGovAuthorized(cur) {
		panic("unauthorized: GovDAO execution required")
	}
	if amountUidox <= 0 {
		panic("amount must be positive")
	}
	switch bucket {
	case "builder":
		if builderSpent+amountUidox > BuilderShare {
			panic("exceeds 25% Builder & Milestone allocation cap")
		}
		builderSpent += amountUidox
	case "lp":
		if lpSpent+amountUidox > LpShare {
			panic("exceeds 20% LP allocation cap")
		}
		lpSpent += amountUidox
	case "treasury":
		if treasurySpent+amountUidox > TreasuryShare {
			panic("exceeds 20% Treasury allocation cap")
		}
		treasurySpent += amountUidox
	case "reserve":
		if reserveSpent+amountUidox > ReserveShare {
			panic("exceeds 10% Multi-Vertical Growth & Security Reserve cap")
		}
		reserveSpent += amountUidox
	default:
		panic("invalid bucket: use builder, lp, treasury, or reserve")
	}
	realmAddr := cur.Address()
	updateReward(realmAddr)
	updateReward(to)
	if err := ledger.Transfer(realmAddr, to, amountUidox); err != nil {
		panic(err)
	}
}

// Burn permanently destroys caller's IDOX (fee rebates, x402 dossier/appraisal lookups, retainage sinks).
func Burn(cur realm, amountUidox int64) {
	if amountUidox <= 0 {
		panic("burn amount must be positive")
	}
	caller := cur.Previous().Address()
	updateReward(caller)
	if err := ledger.Burn(caller, amountUidox); err != nil {
		panic(err)
	}
	totalBurned += amountUidox
}

func NotifyCovReward(cur realm, covAmount int64) {
	if covRealmPath == "" || cur.Previous().PkgPath() != covRealmPath {
		panic("unauthorized: caller is not registered $COV realm")
	}
	if covAmount <= 0 {
		return
	}
	supply := token.TotalSupply()
	if supply > 0 {
		covPerTokenStored += mulDiv(covAmount, precision, supply)
		totalCovDistributed += covAmount
	}
}

func updateReward(addr address) {
	key := addr.String()
	bal := token.BalanceOf(addr)
	paid := getInt64(userCovPaid, key)
	earned := getInt64(covAccrued, key) + mulDiv(bal, covPerTokenStored-paid, precision)
	covAccrued.Set(key, earned)
	userCovPaid.Set(key, covPerTokenStored)
}

func PendingCov(addr address) int64 {
	key := addr.String()
	bal := token.BalanceOf(addr)
	paid := getInt64(userCovPaid, key)
	return getInt64(covAccrued, key) + mulDiv(bal, covPerTokenStored-paid, precision)
}

func ConsumeClaimableCov(cur realm, holder address) int64 {
	if covRealmPath == "" || cur.Previous().PkgPath() != covRealmPath {
		panic("unauthorized: caller is not registered $COV realm")
	}
	updateReward(holder)
	key := holder.String()
	amount := getInt64(covAccrued, key)
	covAccrued.Set(key, int64(0))
	return amount
}

func TotalSupply() int64                     { return token.TotalSupply() }
func TotalBurned() int64                     { return totalBurned }
func BalanceOf(owner address) int64          { return token.BalanceOf(owner) }
func Allowance(owner, spender address) int64 { return token.Allowance(owner, spender) }

func Transfer(cur realm, to address, amount int64) {
	from := cur.Previous().Address()
	updateReward(from)
	updateReward(to)
	if err := ledger.Transfer(from, to, amount); err != nil {
		panic(err)
	}
}

func Approve(cur realm, spender address, amount int64) {
	owner := cur.Previous().Address()
	if err := ledger.Approve(owner, spender, amount); err != nil {
		panic(err)
	}
}

func TransferFrom(cur realm, from, to address, amount int64) {
	spender := cur.Previous().Address()
	updateReward(from)
	updateReward(to)
	if err := ledger.TransferFrom(spender, from, to, amount); err != nil {
		panic(err)
	}
}

func Render(path string) string {
	out := "# $IDOX Token — Multi-Vertical Credit Fuel & Covenant Accumulator\n\n"
	out += ufmt.Sprintf("- **Initial Cap / Circulating Supply:** %d / %d IDOX (Burned: %d IDOX)\n", token.TotalSupply()/unit, TotalCap/unit, totalBurned/unit)
	out += ufmt.Sprintf("- **Builder & Milestone Rewards (25%%):** %d / %d IDOX\n", builderSpent/unit, BuilderShare/unit)
	out += ufmt.Sprintf("- **GnoSwap Liquidity & LP (20%%):** %d / %d IDOX\n", lpSpent/unit, LpShare/unit)
	out += ufmt.Sprintf("- **Treasury & Ops (20%%):** %d / %d IDOX\n", treasurySpent/unit, TreasuryShare/unit)
	out += ufmt.Sprintf("- **Dev Team Vesting (15%%):** Linear %d / %d IDOX · Milestone Bonuses %d / %d IDOX\n", teamLinearClaimed/unit, TeamLinearShare/unit, teamMilestoneUnlocked/unit, TeamMilestoneShare/unit)
	out += ufmt.Sprintf("- **Community Airdrop (10%%):** %d / %d IDOX claimed (Deadline block: %d)\n", airdropClaimedTotal/unit, AirdropShare/unit, airdropDeadline)
	out += ufmt.Sprintf("- **Multi-Vertical Growth, Credit & Security Reserve (10%%):** %d / %d IDOX\n", reserveSpent/unit, ReserveShare/unit)
	out += ufmt.Sprintf("- **Registered $COV Realm:** `%s`\n", covRealmPath)
	out += ufmt.Sprintf("- **Total $COV Streamed to$IDOX Holders (66.667%% share):** %d ucov\n", totalCovDistributed)
	out += ufmt.Sprintf("- **Governance Authority:** `%s` (GovDAO)\n", govDaoPath)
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

func getInt64(t *avl.Tree, key string) int64 {
	if raw := t.Get(key); raw != nil {
		return raw.(int64)
	}
	return 0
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
