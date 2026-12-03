# Cadra Smart Contracts

This folder contains the Foundry smart contract suite for **Cadra**, a Uniswap v4 hook for active, curated liquidity — with accountability enforced at the protocol level, integrated with **Reactive Network** for autonomous cross-chain defense.

---

## 0. The Problem with Existing Curated Liquidity

Protocols like **Bunni** and **Arrakis** already let curators run LP strategies on behalf of depositors on Uniswap. The model works: a curator manages positions, depositors earn yield, and fees are split. But there is a critical gap — **nothing on-chain holds the curator to their stated strategy**.

A curator can promise a narrow tick corridor, a concentration limit, a risk level — and then silently abandon it. Depositors have no on-chain recourse until after losses have accumulated. There is no bond at stake, no epoch-level performance check, and no automatic enforcement if the strategy breaks down.

**Cadra closes that gap.** It doesn't replace Bunni or Arrakis — it adds the accountability layer those protocols are missing. Three primitives make it work:

| Primitive | What it does |
| :--- | :--- |
| **Mandate** | Curator declares a tick corridor and concentration bounds at vault creation. The hook rejects any rebalance that violates these parameters — permanently, with no override. |
| **Bond** | Curator locks USDC before depositors can enter. Each epoch, `settle()` checks whether the vault beat a risk-adjusted pace line. If behind, the bond pays out directly to depositors. Deficit carries forward — the curator cannot reset. |
| **Band Monitor** | `afterSwap` checks whether the pool tick has drifted outside the active mandate range. When it does, `BandLeft` fires. Reactive Network is designed to deliver an `enforce()` callback cross-chain — no keeper bot required. |

This is what the theme "Active Management and Curated Liquidity" actually demands: not just curation, but **verified, enforced, bond-backed curation**.

---

## 1. Architecture Overview

The contracts are built in Solidity `0.8.26` targeting the `cancun` EVM with `via_ir = true` and `optimizer_runs = 1`.

```
contracts/
├── src/
│   ├── CadraHook.sol                # Core Uniswap v4 hook and unlock callback (23,476 B)
│   ├── libraries/
│   │   ├── PaceLib.sol              # Pace benchmark math & Q96/Q128 valuation
│   │   ├── SettlementLib.sol        # Asymmetric ahead/behind settlement math
│   │   ├── MandateLib.sol           # On-chain mandate and range validation rules
│   │   ├── TwapOracle.sol           # Circular ring buffer recording TWAP ticks
│   │   └── LiquidityAmounts.sol     # Concentrated liquidity amount math
│   ├── types/
│   │   ├── Mandate.sol              # Mandate and Range struct definitions
│   │   └── Vault.sol                # Vault, Record, QueuedDeposit/Withdraw structs
│   └── mocks/
│       └── MockERC20.sol            # Test ERC20 token with mint capabilities
├── test/
│   ├── CadraHook.t.sol              # 37 Hook integration & unit tests
│   ├── CadraHook.invariant.t.sol    # Stateful invariant fuzzing suite (512 calls)
│   ├── TwapOracle.t.sol             # Ring buffer TWAP oracle tests (7 tests)
│   ├── PaceLib.t.sol                # Benchmark math & fuzz testing suite (5 tests)
│   ├── SettlementLib.t.sol          # Settlement logic & invariant follower protection (10 tests)
│   └── MandateLib.t.sol             # Mandate constraint validation test suite (10 tests)
├── script/
│   ├── Deploy.s.sol                 # HookMiner salt mining & Unichain hook deploy
│   ├── SeedDemo.s.sol               # Pool initialization & 4 demo curators seeding
│   └── deploy_all.sh                # End-to-end multi-chain automated deployer
├── reactive/                        # Isolated Reactive Network Subproject (Lasna 5318007)
│   ├── src/                         # CadraReactive.sol, CadraCallback.sol
│   ├── test/                        # 15 Reactive & Cross-Chain Integration Tests
│   └── script/                      # DeployReactive.s.sol
├── AUDIT.md                         # Internal security review and threat model. Not externally audited; testnet-only.
├── AUDIT_PACKAGE.md                 # External Audit Firm Engagement Package (889 nSLOC)
└── MIGRATION.md                     # Protocol Migration & Incident Runbook
```

---

## 2. Core Hook Mechanics (`CadraHook.sol`)

`CadraHook` inherits from `BaseHook` and `IUnlockCallback`:
- **Address Flag Mining**: Uses `AFTER_INITIALIZE` (`1 << 12`), `BEFORE_SWAP` (`1 << 7`), and `AFTER_SWAP` (`1 << 6`).
- **Runtime Size**: **24,553 B** (**23 Bytes** of headroom under the EIP-170 hard limit of 24,576 B).
- **Anti-Sandwich Deposits**: Follower shares are calculated and locked at deposit time via `depositWithSlippage()`, referencing TWAP price and `minSharesOut`.
- **Pro-Rata Dual-Token Redemptions**: Queued withdrawals unwind proportional liquidity and pay out both `token0` and `token1` from idle balances.
- **Curator Full Exit**: `closeVault()` permanently stops new deposits and rebalances, unwinds active ranges, and lets followers request claims before the curator withdraws excess bond collateral.
- **Autonomous Enforcement**: When pool price breaches a mandate band, `BandLeft` is emitted. `enforce(vaultId)` is permissionless. It checks if the vault is behind the Pace (`vaultVal < paceVal` and `shortfallBps >= maxShortfallBps`), freezing the curator (`isFrozen = true`, `timesParked++`) and parking 100% of funds into full-range benchmark LP. If already ahead or within tolerance, it returns `false` cleanly without reverting.
- **Liveness-Guaranteed Settlement**: `settle(vaultId)` concludes the epoch. If spot price is temporarily volatile, it reverts to prevent manipulation. If deviation persists beyond `SETTLEMENT_GRACE_PERIOD` (1 hour), it falls back to TWAP valuation, guaranteeing liveness.

---

## 3. Testing & Verification

The suite includes **86 automated tests** (71 in `contracts/`, 15 in `contracts/reactive/`):

```bash
# Run core contracts test suite (71 tests)
forge test

# Run stateful invariant fuzz testing (512 calls across all actors)
forge test --match-test invariant

# Run isolated Reactive subproject suite (15 tests)
cd reactive && forge test
```

### Test Suite Breakdown

- **`CadraHookTest` (37 tests)**: Full Uniswap v4 lifecycle, anti-sandwich deposit locking, dual-token withdrawals, rebalance with active positions, spot deviation grace fallback, and `signalEpochReady` triggers.
- **`CadraHookInvariantTest` (1 test suite / 512 calls)**: Invariants proven: idle token solvency, mandate confinement, multiplier clamping $[2, 20]$, and share conservation.
- **`MandateLibTest` (10 tests)**: Range alignment, minimum width, boundary containment, and concentration caps.
- **`SettlementLibTest` (10 tests)**: Ahead/behind settlement, bond coverage, deficit carry, excess-equals-deficit edge case, protocol fee cap, and follower protection invariant fuzzing.
- **`TwapOracleTest` (7 tests)**: Ring buffer wrap at 256, weighted TWAP average, same-block noop, uninitialized revert, and window-zero passthrough.
- **`PaceLibTest` (5 tests)**: Geometric benchmark liquidity derivation, fee growth tracking, and reference model invariant fuzzing.
- **`CadraReactiveSubprojectTest` (15 tests)**: Cross-chain end-to-end simulation, system contract authentication, proxy authorization, and topic encoding.

### Invariants

| Invariant | Property checked | Why it matters |
| :--- | :--- | :--- |
| `invariant_idleBackedByBalances` | Contract ERC-20 balances ≥ internal `idle0` / `idle1` records at all times | Prevents the hook from promising followers tokens it does not hold — a silent insolvency that wouldn't revert but would cause withdrawals to fail |
| `invariant_mandateBounds` | Every active liquidity range falls strictly within `[mandate.minTick, mandate.maxTick]` | Ensures a curator cannot silently bypass their published tick corridor via a rebalance path the hook missed |
| `invariant_multiplierBounds` | Capacity multiplier stays within `[2, 20]` for every vault | Bounds the curator's managing capacity; a multiplier outside this range would let a curator manage unlimited capital from a small bond or deny them capacity entirely |
| `invariant_sharesAccounting` | `totalShares == sum(followerShares) + curatorShares` for every vault | Proves the share ledger is consistent; a discrepancy would let the protocol mint or burn value silently |

Fuzz settings (`foundry.toml`):

```toml
[profile.default]
fuzz      = { runs = 64 }
invariant = { runs = 16, depth = 32 }   # 512 calls per run

[profile.ci]
fuzz      = { runs = 256 }
invariant = { runs = 64, depth = 64 }   # 4 096 calls per run
```

Run commands:

```bash
# Default invariant suite (512 calls)
forge test --match-test invariant

# CI profile (4 096 calls)
FOUNDRY_PROFILE=ci forge test --match-test invariant

# Coverage report
forge coverage --report lcov
genhtml lcov.info -o coverage/
```

### Static Analysis (Slither)

```bash
slither . --config-file slither.config.json \
  --filter-paths "lib/,test/" \
  --exclude-dependencies
```

Slither has not been run on this deployment. Results are not included.

### Limitations

- **Reactive end-to-end delivery unverified.** The `BandLeft` origin event is confirmed on-chain. The return callback through `CadraReactive → CadraCallback → enforce()` has not been observed on this deployment. `lastEnforceResult(1)` and `lastEnforceTimestamp(1)` remain at zero.
- **No external audit.** The contracts have an internal security review (`AUDIT.md`) and threat model but have not been reviewed by an external audit firm.
- **Testnet only.** All contracts run on Unichain Sepolia (1301) and Reactive Lasna (5318007). No mainnet deployment exists.
- **Short epoch on testnet.** Epoch duration is 1 hour on testnet; production would use 7 days.
- **23-byte contract size headroom.** `CadraHook` is 24,553 bytes against EIP-170's 24,576-byte limit. Any non-trivial addition requires removing code or splitting the contract.
- **Settlement signal required.** Epoch settlement needs a permissionless `signalEpochReady(vaultId)` call to emit `EpochReady`. `epochAlarm.ts` in `web/bots/` is a convenience script; it is not a production dependency.
- **Bond amounts on testnet are small.** Demo vaults carry $2–$26 USDC bonds. Bond mechanics are correct but are not stress-tested at realistic capital levels.
- **Mock USDC, not Circle USDC.** Circle's Unichain Sepolia faucet is capped at 20 USDC per request — not enough for bonds and deposits at any meaningful scale. A `MockERC20` (`0xa44ea7Df0E6b947e9ad2035fD2Dbf4628BbB02C5`) is used instead; it exposes an unrestricted `mint()` so the in-app faucet can dispense 10,000 tokens per click. The `CadraHook` bond and settlement logic is token-agnostic and will work identically with Circle's production USDC on mainnet.

---

## 4. Deployed Contracts (Unichain Sepolia & Reactive Lasna)

| Contract | Network | Address | Explorer Link |
| :--- | :--- | :--- | :--- |
| **CadraHook** | Unichain Sepolia (1301) | `0x2Ef54A1fAB87Cbe2e61ed3368AFaC052587950c0` | [Uniscan](https://sepolia.uniscan.xyz/address/0x2Ef54A1fAB87Cbe2e61ed3368AFaC052587950c0) |
| **Uniswap v4 PoolManager** | Unichain Sepolia (1301) | `0x15D9BE392aF048F47aD6bf49dF0bC4E7962E1005` | [Uniscan](https://sepolia.uniscan.xyz/address/0x15D9BE392aF048F47aD6bf49dF0bC4E7962E1005) |
| **Mock USDC (token0 / bondToken)** | Unichain Sepolia (1301) | `0xa44ea7Df0E6b947e9ad2035fD2Dbf4628BbB02C5` | [Uniscan](https://sepolia.uniscan.xyz/address/0xa44ea7Df0E6b947e9ad2035fD2Dbf4628BbB02C5) |
| **Mock WETH (token1)** | Unichain Sepolia (1301) | `0xd12830e8F2ea28D3A9a2EFdc2041eF3a80F28560` | [Uniscan](https://sepolia.uniscan.xyz/address/0xd12830e8F2ea28D3A9a2EFdc2041eF3a80F28560) |
| **CadraCallback** | Unichain Sepolia (1301) | `0x51f8fa80DB0303f89C70c64B6d8ceC28815F6dAc` | [Uniscan](https://sepolia.uniscan.xyz/address/0x51f8fa80DB0303f89C70c64B6d8ceC28815F6dAc) |
| **Reactive Callback Proxy** | Unichain Sepolia (1301) | `0x9299472A6399Fd1027ebF067571Eb3e3D7837FC4` | [Uniscan](https://sepolia.uniscan.xyz/address/0x9299472A6399Fd1027ebF067571Eb3e3D7837FC4) |
| **CadraReactive (Omni RSC)** | Reactive Lasna Omni (5318007) | `0x41Cb68734009EA9d8147d7075BA2105D530249F6` | [Reactscan](https://lasna.reactscan.net/address/0x41Cb68734009EA9d8147d7075BA2105D530249F6) |

> Read-only checks confirm that the Reactive contract subscribes to the listed hook, its callback recipient is the listed callback, and the callback points back to the hook. `BandLeft` subscription updated to new hook on Lasna (tx `0xb7515694...`). Live `BandLeft` event confirmed on Unichain Sepolia at block 69,110,328 (tx `0x12961816...`). Reactive relay in progress.

### On-Chain Transactions

- **CadraReactive Deployed on Lasna Omni**: [`0xc229c642051e028ed5c4a2ea3516f9418f18e3895b5d229dff63805f461e63db`](https://lasna.reactscan.net/tx/0xc229c642051e028ed5c4a2ea3516f9418f18e3895b5d229dff63805f461e63db) (creates `0x41Cb68734009EA9d8147d7075BA2105D530249F6`)
- **CadraCallback Deployed on Unichain Sepolia** (historical; superseded): [`0x7835463a99ce65d0cbacc6fd3bd2b18f0015e705e6e0e7aac1375dd5d508dcf9`](https://sepolia.uniscan.xyz/tx/0x7835463a99ce65d0cbacc6fd3bd2b18f0015e705e6e0e7aac1375dd5d508dcf9) (creates historical callback; current callback is `0x51f8fa80DB0303f89C70c64B6d8ceC28815F6dAc`)
- **Callback Recipient Linked on Lasna Omni** (historical recipient): [`0x6ef362402205a8de616c9c6ea29fc5cfdfeec8f5ce2a25993f8200beb2fa8b22`](https://lasna-omni.reactscan.net/tx/0x6ef362402205a8de616c9c6ea29fc5cfdfeec8f5ce2a25993f8200beb2fa8b22)
- **Omni System Contract Reserve Initial Deposit (0.5 lREACT)**: [`0x807fbb22a6fe24da903482607fd2bb62fc6b4684da223467d6be539a2dce9fe1`](https://lasna.reactscan.net/tx/0x807fbb22a6fe24da903482607fd2bb62fc6b4684da223467d6be539a2dce9fe1)
- **Omni System Contract Reserve Top-Up (0.8 lREACT, Total 1.3 lREACT)**: [`0xd2e519fac1102c5e967a46033e54af5ef2f89fa99f4870e2d5b6162c03b689e1`](https://lasna.reactscan.net/tx/0xd2e519fac1102c5e967a46033e54af5ef2f89fa99f4870e2d5b6162c03b689e1)
- **Pool Liquidity Seeding on Unichain Sepolia**: [`0x1f752a2dcfae5c09d4b4316b6b28e7a296b51a938132a7554f3429943c646a40`](https://sepolia.uniscan.xyz/tx/0x1f752a2dcfae5c09d4b4316b6b28e7a296b51a938132a7554f3429943c646a40)
- **Live Uniswap v4 Swap Emitting `BandLeft`**: [`0xbd90334f32e57cec739b548f9f7e5d3cb29acaaac1cb6f23373d26c3ffd24825`](https://sepolia.uniscan.xyz/tx/0xbd90334f32e57cec739b548f9f7e5d3cb29acaaac1cb6f23373d26c3ffd24825)
- **Vault #1 Created**: [`0xc3d2eb5619198640bfd17ae25bb924d34f8ada1faba475336f7fcbb4c661f0fa`](https://sepolia.uniscan.xyz/tx/0xc3d2eb5619198640bfd17ae25bb924d34f8ada1faba475336f7fcbb4c661f0fa)
- **Collateral Bond Posted ($5,000 USDC)**: [`0xe6ae92fadf1738ef29416284bb351a91f2e96fd84d690dc9ac11d606f08ffeb7`](https://sepolia.uniscan.xyz/tx/0xe6ae92fadf1738ef29416284bb351a91f2e96fd84d690dc9ac11d606f08ffeb7)

---

## 5. Partner Integrations

The following partner technologies are integrated into Cadra. Each entry states what is used and exactly where it appears in the code.

| Partner | What is used | Where in code |
| :--- | :--- | :--- |
| **Uniswap v4** | `BaseHook`, `IUnlockCallback`, `PoolManager`, flash accounting (`sync` / `settle`), `afterSwap` / `beforeSwap` hooks, `PoolKey`, `StateLibrary`, `TickMath`, `LiquidityAmounts` | `contracts/src/CadraHook.sol` (entire file); `contracts/src/libraries/PaceLib.sol`; `contracts/src/libraries/LiquidityAmounts.sol` |
| **Reactive Network** | `AbstractReactive`, `ISystemContract`, `SYSTEM.subscribe`, `SYSTEM.unsubscribe`, `SYSTEM.requestCallbackV_1_0` — cross-chain event subscription from Lasna (5318007) watching Unichain Sepolia (1301); `enforce()` and `settle()` callbacks designed to deliver without a keeper bot | `contracts/reactive/src/CadraReactive.sol` (full integration); `contracts/reactive/src/CadraCallback.sol` (callback receiver) |
| **Circle USDC** *(production target)* | A `MockERC20` token (`0xa44ea7Df0E6b947e9ad2035fD2Dbf4628BbB02C5`) is used in place of Circle's native USDC on Unichain Sepolia. It serves as `token0` and as the bond currency — the same contract interfaces apply. Circle's official Unichain Sepolia USDC faucet is capped at **20 USDC per request**, which is insufficient for meaningful bond amounts and follower deposits during hackathon testing. The mock token's built-in `mint()` lets the in-app faucet dispense **10,000 tokens per click**, making the full bond-and-deposit lifecycle testable. Full integration with Circle's production USDC (the official Unichain Mainnet or cross-chain CCTP contract) is planned for mainnet deployment. The bond denomination and payout logic in `CadraHook` are identical regardless of which USDC contract is used. | `contracts/src/CadraHook.sol` — `createVault`, `settle`, `_settleSingleDelta`; bond denomination in `contracts/src/types/Vault.sol`; `contracts/src/mocks/MockERC20.sol` |
| **Unichain Sepolia** | Deployment target (chain ID 1301); `StateLibrary.getSlot0` for live tick reads; Uniscan for on-chain verification | All `contracts/script/` deploy scripts; `contracts/src/CadraHook.sol` |
| **Filebase (IPFS)** | Vault metadata (name, description, strategy notes) stored and retrieved via Filebase-pinned IPFS CIDs | `web/src/` — vault creation flow and metadata fetch in `CadraContext.tsx` |
| **Privy** | Wallet connection and authentication for the frontend | `web/src/` — `PrivyProvider` wrapping the Next.js app |

---

## 6. Deployment Guide

### Automated Multi-Chain Broadcast

To deploy across both Unichain Sepolia (1301) and Reactive Lasna (5318007) in a single run:

```bash
./script/deploy_all.sh
```

### Manual Unichain Deployment

```bash
forge script script/Deploy.s.sol --rpc-url https://sepolia.unichain.org --broadcast
```
