# Realm Spec: `dao_station`, `multisig` & `dao_boards` (Community Voting & Shared Wallets)

- **On-Chain Paths (`gnoland-1` Mainnet):**
  - `gno.land/p/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/dao` (`LIVE` — block 2339947)
  - `gno.land/p/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/guard` (`LIVE` — block 2339950)
  - `gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/dao_station` (`PENDING GPAS` — block 2348425)
  - Local Workspace Extras: `r/.../multisig` & `r/.../dao_boards` (`gnodev` tested)
- **Owner Portal:** `dao.idox.studio` (`~/idox-dao-station/web/index.html`)

## 1. Plain-English Purpose (For Everyday Users)
`dao_station` is the **Community Voting & Shared Wallet hub**. Groups use it to vote on funding proposals, protect shared funds with automatic **Built-In Safety Rules**, spin up **Shared Wallets** that require multiple team members to click Approve, and review AI-drafted actions in plain English before signing.

## 2. What Is Built & Verified
- **Proposals & Safety Caps (`p/dao`, `p/guard`, `r/dao_station`):** `CreateProposal`, `Vote`, `Finalize`, `Execute` with quorum, timelock, single-payout caps, rolling spend limits, cooldowns, and pause switch (`:json/guard`, `:json/gate`, `:json/proposals`).
- **Shared Wallets (`r/multisig`):** On-demand M-of-N wallet factory (`CreateMultisig`, `Propose`, `Approve`, `Execute`).
- **Open Community Boards (`r/dao_boards`):** Reuses `p/rooms` with `OpenGate` (`CreateRoom`, `PostPublic`, `:json/rooms`, `:json/room/<id>`).
- **AI Assistant Bridge (`idox-mcp`):** 11-tool MCP server (`idox_list_proposals`, `idox_get_proposal`, `idox_build_proposal_tx`, `idox_build_vote_tx`, `idox_get_dao_guard` + 6 core IDOX tools) paired with the plain-English signer tab.

## 3. Remaining Work (Strict Checklist)
- [ ] **Watch GPAS Activation for `r/dao_station`:** Flip `dao.idox.studio` from GPAS banner to live once enabled on `gnoland-1`.
- [ ] **Deploy `r/multisig` & `r/dao_boards` to `gnoland-1`:** When ready to move Shared Wallets and open DAO forums from `gnodev` to mainnet.
- [ ] **Wire `dao.idox.studio` Custom Domain:** Confirm GitHub Pages CNAME (`dao.idox.studio`) is live alongside `grants` and `launchpad`.

## 4. Scope Lock — Do Not Build Into `dao_station`
- **Do not route routine milestone payouts through multisig** — keep routine step payouts automated in `idox` / `idox_pools`, and reserve Shared Wallets for setup, disputes, and pause authority.
- **No token-weighted `$COV` / `$IDOX` voting yet** until token realms launch on mainnet.
- **No badge-gated private project chats here** — those live in `idox_rooms`.
