# IDOX Language Guide: Everyday User Terms vs. Developer Backend

**Core UX Rule:** *Familiar on the surface, sovereign underneath.*
Everyday users should never see raw blockchain units, contract function names, or legal/crypto jargon in buttons or forms. Developers and auditors can always trace every friendly label back to its exact on-chain mechanic below.

---

## 1. Core Protocol & Project Accounts (`idox`)
| What Users See (Frontend & Guides) | What Devs See (On-Chain / Backend) | Plain-English Meaning |
| :--- | :--- | :--- |
| **Protected Project Account** | `ProjectVault` (`idox` realm) | A project budget locked safely until each step is verified |
| **Milestone Step** | `Tranche` / `Milestone` | One funded stage of a project (e.g., "Materials", "Final Sign-Off") |
| **Built-In Safety Rules** | `GuardrailPolicy` (`p/.../guard`) | Automatic spending limits that protect funds even if an AI errs |
| **Max Per Payout** | `MaxSinglePayout` | Largest single release allowed at one time |
| **24-Hour Spend Cap** | `DailySpendLimit` (~43,200 blocks) | Total amount that can leave the account in a rolling 24 hours |
| **Wait Time Between Payouts** | `CooldownBlocks` | Built-in pause between consecutive automated releases |
| **Pause Switch** | `Paused` (circuit breaker) | Instant stop button that freezes automated payouts |
| **Automated Proof Checker** | `idox-agent` (`AIAuditAndRelease`) | Off-chain AI reviewer that checks uploaded proof against the rules |
| **Shared Funding Pool** | `DeFi-Lite Pool` (`defi_lite.gno`) | A group pool where supporters chip in and share returns on repayment |
| **GNOT** (formatted decimals) | `ugnot` (`1 GNOT = 1,000,000 ugnot`) | Always display and accept whole/decimal GNOT; convert silently |

## 2. Identity & Access (`idox_creds` & `idox_rooms`)
| What Users See (Frontend & Guides) | What Devs See (On-Chain / Backend) | Plain-English Meaning |
| :--- | :--- | :--- |
| **Verified Badge** | Soulbound GRC721 (`idox_creds`) | A personal, non-transferable license or role badge tied to a wallet |
| **Request Verification** | Off-chain review -> `MintDomainCredential` | How regular users apply (only approved issuers see the mint form) |
| **Community Board** | `PUBLIC_BOARD` (`idox_rooms` / `p/rooms`) | Open discussion thread linked to a project, grant, or proposal |
| **Private Project Chat** | `PRIVATE_VAULT` (E2EE + `HeadCID`) | Encrypted room for verified project members only |

## 3. Credit Pools & Asset History (`idox_pools` & `idox_appraisal`)
| What Users See (Frontend & Guides) | What Devs See (On-Chain / Backend) | Plain-English Meaning |
| :--- | :--- | :--- |
| **Project Funding Pool** | `ContractPool` (`idox_pools`) | Structured project funding with Priority (Senior) & Growth (Junior) tiers |
| **Locked Agreement** | `CoreTerms` snapshot | Base terms frozen at sign-off so nobody can change the rules mid-job |
| **Reserve Buffer** | Contingency Sleeve (10%–15%) | Pre-approved cushion for unexpected scope changes |
| **Scope Change** | Append-Only `ChangeOrder` | Adds a new step from the reserve buffer without erasing history |
| **3-Party Sign-Off** | Draft 3-of-3 Signatures | Funder, Client, and Builder all approve final terms before launch |
| **Property / Asset History** | `idox_appraisal` (`LocationID` / `WorkRecord`) | Permanent, transferable record of verified work ("Carfax" for assets) |

## 4. Governance & AI Tools (`dao_station`, `multisig`, `idox-mcp`)
| What Users See (Frontend & Guides) | What Devs See (On-Chain / Backend) | Plain-English Meaning |
| :--- | :--- | :--- |
| **Community Proposal** | `Proposal` (`p/.../dao` / `dao_station`) | A community vote to fund a project, pay a bill, or take a poll |
| **Shared Wallet** | M-of-N `Multisig` (`r/.../multisig`) | A joint wallet requiring multiple team members to click Approve |
| **AI Assistant Reviewer** | `idox-mcp` + Adena Signer Bridge | Plain-English summary of an AI-drafted action before you sign it |

---

## Frontend Copy Rules (Enforce Across All 4 Portals)
1. **No raw units in inputs:** Never ask a user to type `ugnot`, `bps`, or block counts—accept **GNOT**, **%**, and **hours/minutes** and convert in JS.
2. **No pre-filled dev strings:** Never pre-populate inputs with `QmSpec`, `dao-main`, or test hashes—use clean empty placeholders.
3. **Hide admin-only forms by default:** Only show minting, guardrail-edit, or issuer panels when the connected wallet matches `adminAddr` (or when **Demo Mode** is toggled on).
4. **Always explain "Why Waiting":** If a button is locked, show a one-line human reason (e.g., *"Requires a Verified Electrician Badge"* instead of `ERR_BADGE_MISMATCH`).
