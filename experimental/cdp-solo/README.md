# Standalone `$IXC` Autonomous LP Vaults (Experimental)

Air-gapped, GnoSwap-only CDP prototype decoupled from `idox`, `idox_creds`, `idox_pools`, and `idox_appraisal`.

- **Single-sided only:** Users mint non-pegged `$IXC` protocol credit units exclusively against their own full-range GnoSwap LP NFTs (all 4 fee tiers: spacings `1 / 10 / 60 / 200`). Zero third-party lender pools.
- **Immutable bounds & internal reserve:** Risk ratios (`165%` Min CR, `130%` Liq CR, `100 bps` unstake buffer, rolling 24h mint caps) are hard-coded constants. Yield splits `85%` to vault owner debt reduction and `15%` to an internal, non-distributable `badDebtBuffer`.
- **On-chain TWAP pricing:** Deterministic zero-import 128-bit Q63 valuation (`twap_oracle.gno`) + cardinality-safe hybrid `r/gnoswap/pool` adapter (`adapters/gnoswap_pool_adapter.gno`) with automatic `token0`/`token1` orientation handling and a 300-tick spot-vs-TWAP circuit breaker.
- **One-time adapter & minter locks:** `ixc_token.GovSetCDPRealm` and `idox_cdp.LockAdapters` lock permanently after initial configuration; `r/gov/dao` retains only a `GovDAOPauseNewMinting` switch that cannot freeze repayments, vault closures, or liquidations.
