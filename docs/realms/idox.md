# Realm Spec: `idox` (Protected Project Accounts & Built-In Safety Rules)

- **On-Chain Path:** `gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/idox`
- **Status:** `LIVE (gnoland-1 Mainnet)` · `LIVE (onyx-1 as idox_v2)`
- **Owner Portals:** `idox.studio` (Hub) · `grants.idox.studio` (Grants)
- **Source Folder:** `ehartman85/IDOX/realm/`

## 1. Plain-English Purpose
`idox` provides **Protected Project Accounts** for milestone-based work and open-source grants. A sponsor locks a project budget broken into clear steps, and funds release step-by-step only after proof is verified and every **Built-In Safety Rule** passes (required badge match, single-payout cap, 24-hour spend cap, cooldown period, and Pause Switch off).

## 2. What Is Built & Verified (Live on Mainnet)
- **Write Functions:** `CreateVault`, `CreateVaultCSV`, `SubmitProof`, `AIAuditAndRelease`, `RejectMilestone`, `SwapContractor` (builder reassignment), `CancelVault` (safe CEI refund of unreleased funds), `IssueBadge`, `SetGuardrailPolicy`.
- **Read Routes:** Native Gnoweb `Render` (`/`, `:vault/{id}`, `:builder/{addr}`, `:audits`), proof-checker feed (`:agent/pending`), and frontend JSON routes (`:json/policy`, `:json/vaults`, `:json/vault/{id}`, `:json/builder/{addr}`, `:json/audits`).
- **Safety Rules:** `MaxSinglePayout`, rolling 24h `DailySpendLimit`, `CooldownBlocks`, `RequireBadgeMatch`, `Paused` kill-switch, `BankerTypeOriginSend` (`IsUserCall()`) deposit isolation, and 5 MB IPFS cap in `idox-agent`.

## 3. Remaining Work
- [ ] **Clear "Why Waiting" Status Pills:** Show a one-line human reason whenever a step is paused or awaiting a badge.
- [ ] **Seed 1 Clean Public Grant Demo on `gnoland-1`:** So first-time visitors see an open-source milestone workflow immediately.

## 4. Scope Lock — Do Not Build Into `idox`
- **No cross-realm Soulbound NFT delegation** -> lives in `idox_creds`.
- **No community voting or shared wallets** -> lives in `dao_station` / `multisig`.
- **No RWA, credit-pool, or token emission mechanics** -> kept out of core `idox`.
