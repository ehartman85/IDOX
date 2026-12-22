# IDOX Use Cases

IDOX is designed as a modular coordination foundation on **Gno.land**. Teams can adopt a single pure package (`p/guard`, `p/rooms`, `p/dao`) or compose the full milestone stack.

---

## 1. Open-Source Grants & Ecosystem Bounties
* **The Problem:** Grant committees burn cycles reviewing routine progress updates, or lump-sum grants get paid upfront with zero accountability.
* **How IDOX Solves It:** Grants are funded into a **Protected Project Account** (`idox`) split into verifiable milestone steps (architecture, testnet deploy, audit, release). Contributors submit proofs on-chain, automated checks verify deliverables against hard-coded safety caps, and unreleased funds refund cleanly if a milestone is canceled.

## 2. Guardrailed AI Agent Treasuries
* **The Problem:** Giving an autonomous AI agent direct access to a wallet risks prompt-injection drains or runaway execution loops.
* **How IDOX Solves It:** `p/.../guard` enforces `MaxSinglePayout`, rolling 24-hour `DailySpendLimit`, `CooldownBlocks`, and a `Paused` kill-switch directly inside GnoVM, mirrored locally by `idox-agent` and separated from zero-key `idox-mcp` drafting.

## 3. Verifiable Role Gating & Contributor Reputation
* **The Problem:** Communities struggle to gate discussions, reviews, or payouts to vetted reviewers and core builders without storing personal data on-chain.
* **How IDOX Solves It:** `idox_creds` issues non-transferable Soulbound badges (`dao_reviewer`, `grant_recipient`, `security_auditor`, `core_builder`) with expiration and instant revocation. Revoking a badge immediately removes write access in `idox_rooms` on the next block.

## 4. Modular DAO Operations & Shared Wallets
* **The Problem:** DAOs need lightweight proposals, shared sign-off wallets, and discussion forums without bloated off-chain backends.
* **How IDOX Solves It:** `dao_station`, `multisig`, and `dao_boards` combine quorum/timelock voting, M-of-N shared wallets, treasury spend firewalls, and open boards with plain-English transaction previews for Adena signers.
