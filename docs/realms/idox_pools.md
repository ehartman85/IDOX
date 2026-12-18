# Realm Spec: `idox_pools` (Project Funding Pools)

- **On-Chain Path:** `gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/idox_pools`
- **Status:** `LIVE (gnoland-1 Mainnet — block 2330552)` · CSV router staged for seeding
- **Owner Portals:** `launchpad.idox.studio` · `idox.studio` (Shared Funding Pools tab)

## 1. Plain-English Purpose (For Everyday Users)
`idox_pools` lets multiple supporters team up to fund larger real-world or community projects under a **Locked Agreement**.
- **Priority Tier (Senior):** Paid back first with steadier target returns.
- **Growth Tier (Junior):** Higher target return in exchange for taking first-loss risk alongside the sponsor.
- **Reserve Buffer (10%–15%):** Pre-approved cushion for legitimate **Scope Changes** without erasing the original terms.

## 2. What Is Built & Verified (Live on Mainnet)
- **Multi-Vertical Support:** `CreateContractPool`, `CreateCreditFacility`, `CreateSelfFundedPool` across construction, equipment, clean energy, trade finance, and commercial credit.
- **Locked Agreement (`CoreTerms`):** Freezes budget, `ContingencyCap`, Priority/Growth targets & APR, deadlines, `MaxSinglePayout`, and `CooldownBlocks`.
- **Lifecycle & Governance:** `StatusSeeding -> StatusActive -> StatusClosed/Cancelled`, append-only `ChangeOrder` tracking, and `ParamAdmin` / `ParamsMutable` 3-party sign-off locks.
- **Read Routes:** `Render("")` and `:board/feed` (`POOL|<id>|<status>|<vertical>|...`).
- **Dormant `$IDOX` Hooks:** `ApplyIdoxOperatorBond` (retainage 10% -> 2%) and `ApplyIdoxFeeRebate` (inactive until token launch).

## 3. Remaining Work (Strict Checklist)
- [ ] **Seed Pool #1 on `gnoland-1`:** Publish the first demo pool via the CSV router (`MsgCall`) with its Risk Memo.
- [ ] **Wire Interactive Pool Cards:** Parse `:board/feed` on `idox.studio` and `launchpad.idox.studio` with `%` APR (never `bps`) and **Fund Priority / Fund Growth** buttons.
- [ ] **Plain-English Copy Pass:** Use *Priority / Growth Tier*, *Reserve Buffer*, and *Scope Change* on all user screens.

## 4. Scope Lock — Do Not Build Into `idox_pools`
- **No live `$IDOX` / `$COV` bonding yet** until token realms launch on mainnet.
- **No built-in secondary trading or AMM swaps.**
- **No simple single-sponsor escrows (`idox`) or property timelines (`idox_appraisal`).**
