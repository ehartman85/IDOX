# IDOX Language Guide: Everyday User Terms vs. Developer Backend

**Core UX Rule:** *Familiar on the surface, sovereign underneath.*
Everyday users should never see raw blockchain units or intimidating jargon in buttons or forms. Developers and auditors can always trace every friendly label back to its exact on-chain identifier below.

---

## 1. Core Project Accounts & Safety Rules (`idox` & `p/guard`)
| What Users See (Frontend & Guides) | What Devs See (On-Chain / Backend) | Plain-English Meaning |
| :--- | :--- | :--- |
| **Protected Project Account** | `ProjectVault` (`idox` realm) | A project budget locked safely until each step is verified |
| **Milestone Step** | `Milestone` | One funded stage of a project (e.g., "Audit", "Mainnet Release") |
| **Built-In Safety Rules** | `GuardrailPolicy` (`p/.../guard`) | Automatic spending limits that protect funds even if an AI errs |
| **Max Per Payout** | `MaxSinglePayout` | Largest single release allowed at one time |
| **24-Hour Spend Cap** | `DailySpendLimit` (~43,200 blocks) | Total amount that can leave the account in a rolling 24 hours |
| **Wait Time Between Payouts** | `CooldownBlocks` | Built-in pause between consecutive automated releases |
| **Pause Switch** | `Paused` (circuit breaker) | Instant stop button that freezes automated payouts |
| **Automated Proof Checker** | `idox-agent` (`AIAuditAndRelease`) | Off-chain AI reviewer that checks uploaded proof against the rules |
| **Builder / Contributor** | `Contractor` (on-chain struct field) | Wallet address that submits milestone proofs and receives payouts |
| **GNOT** (formatted decimals) | `ugnot` (`1 GNOT = 1,000,000 ugnot`) | Display and accept whole/decimal GNOT; convert silently in JS |

## 2. Identity & Rooms (`idox_creds` & `idox_rooms`)
| What Users See (Frontend & Guides) | What Devs See (On-Chain / Backend) | Plain-English Meaning |
| :--- | :--- | :--- |
| **Verified Badge** | Soulbound GRC721 (`idox_creds`) | A personal, non-transferable role badge tied to a wallet |
| **Request Verification** | Off-chain review -> `MintDomainCredential` | How regular users apply (only approved issuers see the mint form) |
| **Community Board** | `PUBLIC_BOARD` (`idox_rooms` / `p/rooms`) | Open discussion thread linked to a project, grant, or proposal |
| **Private Project Chat** | `PRIVATE_VAULT` (E2EE + `HeadCID`) | Encrypted room for verified project members only |

## 3. Governance & AI Tools (`dao_station`, `multisig`, `idox-mcp`)
| What Users See (Frontend & Guides) | What Devs See (On-Chain / Backend) | Plain-English Meaning |
| :--- | :--- | :--- |
| **Community Proposal** | `Proposal` (`p/.../dao` / `dao_station`) | A community vote to fund a project, pay a grant, or take a poll |
| **Shared Wallet** | M-of-N `Multisig` (`r/.../multisig`) | A joint wallet requiring multiple team members to click Approve |
| **AI Assistant Reviewer** | `idox-mcp` + Adena Signer Bridge | Plain-English summary of an AI-drafted action before you sign it |

---

## Frontend Copy Rules
1. **No raw units in inputs:** Never ask a user to type `ugnot`, `bps`, or block counts—accept **GNOT**, **%**, and **hours/minutes** and convert in JS.
2. **No pre-filled dev strings:** Use clean empty placeholders rather than test hashes or dev slugs.
3. **Hide admin-only forms by default:** Only show minting or safety-rule edit panels when the connected wallet matches `adminAddr` (or Demo Mode is toggled on).
4. **Always explain "Why Waiting":** If an action is blocked, show a one-line human reason instead of raw panic strings.
