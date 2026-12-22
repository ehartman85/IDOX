# Standalone `$IXC` Autonomous LP Vaults (Experimental — Parked on `onyx-1`)

Air-gapped, GnoSwap-only CDP prototype decoupled from the core `idox`, `idox_creds`, `idox_rooms`, `idox_pools`, and `idox_appraisal` stack.

## Architecture Highlights
- **Single-sided only:** Users mint non-pegged `$IXC` protocol credit units exclusively against their own full-range GnoSwap LP NFTs (all 4 fee tiers: spacings `1 / 10 / 60 / 200`). Zero third-party lender pools.
- **Immutable bounds & internal reserve:** Risk ratios (`165%` Min CR, `130%` Liq CR, `100 bps` unstake buffer, `100k` single / `500k` 24h / `5M` global caps) are hard-coded constants. Harvested yield splits `85%` to vault debt reduction and `15%` to an internal, non-distributable `badDebtBuffer`.
- **On-chain Q63 TWAP pricing:** Deterministic zero-import 128-bit Q63 valuation (`twap_oracle.gno`) + cardinality-safe hybrid `r/gnoswap/pool` adapter (`adapters/gnoswap_pool_adapter.gno`) with cached `token0`/`token1` orientation handling and a 300-tick spot-vs-TWAP circuit breaker.
- **One-time locks:** `ixc_token.GovSetCDPRealm` and `idox_cdp.LockAdapters` lock permanently after setup; `r/gov/dao` retains only `GovDAOPauseNewMinting` (never freezes repayments, closures, or liquidations).

## Live `onyx-1` Verification Record
- **`ixc_token_solo`:** `gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/ixc_token_solo` (deployed height `2036579`, locked to `idox_cdp_solo` at `2036628`)
- **`idox_cdp_solo`:** `gno.land/r/g1stjpk272rj9nfsca8q7yzeesp7nfv0ysz08mne/idox_cdp_solo` (locked `GnoSwapHybridTWAPOracle(600)` at `2036629`)
- **Verified Round-Trip (Vault #2, `wugnot:GNS:3000`, `100M` liquidity -> `101,621,102` TWAP valuation):**
  - `PokeTWAP` anchor (`2036630`) + mature poke (`2036988`)
  - `DepositFullRangeLP` (`2037035`, `32.85M` gas) -> `BorrowIXC` `10M uixc` (`2037036`, `36.47M` gas)
  - `HarvestAndRepay` `2M` (`2037037`, `1.7M` auto-repaid / `0.3M` buffer, `5.24M` gas)
  - `RepayIXC` `8.3M uixc` (`2037038`, `8.70M` gas) -> `CloseVault` (`2037039`, `4.99M` gas)
- **MCP Integration:** Gated behind opt-in `-enable-cdp` (`IDOX_ENABLE_CDP=true`) in `idox-mcp`; verified live against `idox_cdp_solo:json/cdp`.

## Open Items Before Any Future Mainnet Consideration
1. Wire real `r/gnoswap/position` + `r/gnoswap/staker` LP NFT custody into `LPCustodyAdapter`.
2. Wire `r/gnoswap/router` swap-to-`$IXC` + `ixc_token.Burn` inside `HarvestAndRepay` so auto-repaid principal burns circulating `$IXC` supply 1-for-1.
3. Re-benchmark gas on `onyx-1` with the cached `orientCache` + `TWAPTickWithSpot` optimization (reduces steady-state cross-realm calls from 6 to 1 per valuation).
4. Legal/regulatory review before exposing any CDP realm on `gnoland-1`.
