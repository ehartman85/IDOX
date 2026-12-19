# IDOX Use Cases: One Engine, Many Applications

At its core, IDOX is industry-agnostic: it powers any workflow where **capital releases in stages against verified proof, clear contract terms, and active credentials**.

---

## 1. Startup Crowdfunding & Community Launchpads (`launchpad.idox.studio`)

IDOX gives startups and early-stage builders a safer, transparent alternative to traditional fundraising and blind token launches. Instead of asking backers to hand over a lump sum upfront and hope for the best, founders run a milestone-backed raise:

* **Post an RFP & Define KPIs:** A startup publishes its roadmap, funding target, and clear KPIs or deliverables upfront, then locks the agreement into a **Shared Funding Pool**.
* **Community Backers Fund the Pool:** Everyday supporters review the builder's verified track record, risk grade, and milestone schedule, and pool capital together to fund the raise.
* **Milestone-Gated Releases & Controlled Pivots:** Capital unlocks step-by-step only as the startup proves it hit each target. If development shifts in a new but valuable direction, the team can propose an append-only **Scope Change** (`ChangeOrder`) drawn from a pre-agreed **Reserve Buffer** (10%–15%) without rewriting the original contract.
* **Aligned Upside:** As the project operates or repays, yield and protocol revenue flow back to the community funding group—aligning founders and early backers from day one.

---

## 2. Built for Anything With a Contract

If an agreement has defined terms, parties, and deliverables, it can run on IDOX. Rather than forcing users to write smart contracts from scratch, IDOX uses **semi-populated contract templates** paired with a frontend parameter configurator:

* **Plug-and-Play Agreements:** Pre-locked templates define standard safety clauses, required badges, retention rules, and verification rubrics for any category—such as grants, DAO treasuries, launchpad raises, service retainers, or equipment leases.
* **Custom Variables & Locked Terms:** Parties fill in deal-specific variables (budget, parties, milestones, payout caps), pin the human-readable agreement to IPFS, and lock an immutable `CoreTerms` snapshot on-chain.
* **No Bait-and-Switch:** In draft mode, any edit to a custom parameter automatically resets all required party signatures (Funder, Client, Operator) until everyone signs off on the exact final terms.

---

## 3. On-Chain, DAO & AI Coordination (Ready Today)

* **DAO Grants & Contributor Bounties (`grants.idox.studio`):** Lock `$GNOT`, `$IDOX`, or `$COV` against GitHub PRs, testnet deployments, or design deliverables—releasing payouts automatically once tests pass or proofs verify, eliminating multisig bottlenecks on routine work while keeping multisigs for high-level parameter setup and settlement.
* **Autonomous AI Agent Treasury Firewalls:** Give AI agents a non-custodial spending box where the agent can propose actions, while the GnoVM deterministically enforces single-payout caps, rolling 24-hour spend limits, cooldowns, and allowlists—even if the LLM hallucinates or gets prompt-injected.
* **Bug Bounty & Security Audit Vaults:** Whitehats submit encrypted reproduction proofs via IPFS; the automated checker verifies the exploit in an isolated runner before unlocking tiered payouts.
* **Liquidity & Incentive Vesting:** Route liquidity mining rewards (such as on GnoSwap) through guarded vaults that check rolling 24-hour pool depth and spread metrics before releasing emissions.
* **Cross-Chain Settlement Watchdogs:** Release relayer fees or collateral only after verifying finality of an origin-chain burn or packet (such as AtomOne to Gno.land).

---

## 4. Broader Real-World & Community Uses

* **Parametric Disaster & Weather Relief:** Release immediate micro-grants for tarping, generators, or debris clearing upon verifying geotagged photos alongside official storm-track hashes, bounded by daily spend caps.
* **Ecological & Conservation Bounties:** Unlock multi-month payouts for reforestation, soil restoration, or invasive species removal verified via time-lapse photos and GPS logs.
* **Community Events & Local Vendors:** Stage deposits for sound engineers, caterers, and artists—releasing payouts on verified load-in, setup, and teardown proofs.
* **Custom Commissions, Retainers & Nonprofit Grants:** Protect peer-to-peer commissions (art, instruments, collectibles), agency/engineering retainers, or youth and vocational program grants by tying payouts to verified receipts and progress logs.
* **Future Regulated Verticals (Post-Funding):** Commercial equipment/fleet financing, clean-energy installs, trade finance, and construction/real-estate credit—already baked into the underlying schema and ready to activate once dedicated legal and compliance teams are in place.
