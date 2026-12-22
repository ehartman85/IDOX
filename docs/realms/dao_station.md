# Realm Spec: `dao_station`, `multisig` & `dao_boards` (Community Voting & Shared Wallets)

- **On-Chain Paths (`gnoland-1` Mainnet):**
  - `gno.land/p/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/dao` (`LIVE` — block 2339947)
  - `gno.land/p/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/guard` (`LIVE` — block 2339950)
  - `gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/dao_station` (`LIVE` — enabled block 2364948)
  - `gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/multisig` (`LIVE` — block 2340217)
  - `gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/dao_boards` (`LIVE` — block 2340197)
- **Owner Portal:** `dao.idox.studio` (`ehartman85/idox-dao-station`)

## 1. Plain-English Purpose
`dao_station` is the **Community Voting & Shared Wallet hub**. Teams vote on funding proposals, protect shared treasuries with automatic **Built-In Safety Rules**, create M-of-N **Shared Wallets**, and inspect AI-drafted actions in plain English before signing.

## 2. What Is Built & Verified (Live on Mainnet)
- **Proposals & Safety Caps (`p/dao`, `p/guard`, `r/dao_station`):** `CreateProposal`, `Vote`, `Finalize`, `Execute` with quorum, timelock, single-payout cap, rolling spend cap, cooldowns, and pause switch (`:json/guard`, `:json/gate`, `:json/proposals`).
- **Shared Wallets (`r/multisig`):** On-demand M-of-N wallet factory (`CreateMultisig`, `Propose`, `Approve`, `Execute`).
- **Open Community Boards (`r/dao_boards`):** Reuses `p/rooms` with `OpenGate` (`general` room seeded on mainnet).
- **AI Assistant Bridge (`idox-mcp`):** Zero-key MCP tools paired with the plain-English signer tab on `dao.idox.studio`.

## 3. Remaining Work
- [ ] **Wire `SetSoulboundGate`:** Connect `dao_station` voter gating to `idox_creds` when transitioning out of allowlist mode.
- [ ] **Evaluate `dao_station_v2` Rollout:** Decide when to promote local `launch_spec.gno` features to mainnet.

## 4. Scope Lock — Do Not Build Into `dao_station`
- **Keep routine milestone payouts in `idox`** — reserve Shared Wallets for setup, disputes, and pause authority.
- **No badge-gated private project chats here** — those live in `idox_rooms`.
