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
| **Band Monitor** | `afterSwap` checks whether the pool tick has drifted outside the active mandate range. When it does, `BandLeft` fires. Reactive Network delivers an `enforce()` callback cross-chain within seconds — no keeper bot required. |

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
│   ├── CadraHook.t.sol              # 17 Hook integration & unit tests
│   ├── CadraHook.invariant.t.sol    # Stateful invariant fuzzing suite (512 calls)
│   ├── PaceLib.t.sol                # Benchmark math & fuzz testing suite (5 tests)
│   ├── SettlementLib.t.sol          # Settlement logic & invariant follower protection (6 tests)
│   └── MandateLib.t.sol             # Mandate constraint validation test suite (10 tests)
├── script/
│   ├── Deploy.s.sol                 # HookMiner salt mining & Unichain hook deploy
│   ├── SeedDemo.s.sol               # Pool initialization & 4 demo curators seeding
│   └── deploy_all.sh                # End-to-end multi-chain automated deployer
├── reactive/                        # Isolated Reactive Network Subproject (Lasna 5318007)
│   ├── src/                         # CadraReactive.sol, CadraCallback.sol
│   ├── test/                        # 8 Reactive & Cross-Chain Integration Tests
│   └── script/                      # DeployReactive.s.sol
├── AUDIT.md                         # Formal Security & Threat Model Report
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
- **Autonomous Enforcement**: When pool price breaches a mandate band, `BandLeft` is emitted. While `enforce(vaultId)` is permissionless, Reactive Network eliminates reliance on off-chain keeper infrastructure or profit incentives, autonomously guaranteeing execution via `CadraCallback` in ~1 second. It checks if the vault is behind the Pace (`vaultVal < paceVal` and `shortfallBps >= maxShortfallBps`), freezing the curator (`isFrozen = true`, `timesParked++`) and parking 100% of funds into full-range benchmark LP. If already ahead or within tolerance, it returns `false` cleanly without reverting.
- **Liveness-Guaranteed Settlement**: `settle(vaultId)` concludes the epoch. If spot price is temporarily volatile, it reverts to prevent manipulation. If deviation persists beyond `SETTLEMENT_GRACE_PERIOD` (1 hour), it falls back to TWAP valuation, guaranteeing liveness.

---

## 3. Testing & Verification

The suite includes **70 automated tests** (62 in `contracts/`, 8 in `contracts/reactive/`):

```bash
# Run core contracts test suite (39 tests)
forge test

# Run stateful invariant fuzz testing (512 calls across all actors)
forge test --match-test invariant

# Run isolated Reactive subproject suite (8 tests)
cd reactive && forge test
```

### Test Suite Breakdown:
- **`CadraHookTest` (36 tests)**: Full Uniswap v4 lifecycle, anti-sandwich deposit locking, dual-token withdrawals, rebalance with active positions, spot deviation grace fallback, and `signalEpochReady` triggers.
- **`CadraHookInvariantTest` (1 test suite / 512 calls)**: Invariants proven: idle token solvency, mandate confinement, multiplier clamping $[2, 20]$, and share conservation.
- **`MandateLibTest` (10 tests)**: Range alignment, minimum width, boundary containment, and concentration caps.
- **`SettlementLibTest` (10 tests + fuzz)**: Ahead/behind settlement, bond coverage, deficit carry, excess-equals-deficit edge case, protocol fee cap, and follower protection invariant fuzzing.
- **`TwapOracleTest` (7 tests)**: Ring buffer wrap at 256, weighted TWAP average, same-block noop, uninitialized revert, and window-zero passthrough.
- **`PaceLibTest` (5 tests)**: Geometric benchmark liquidity derivation, fee growth tracking, and reference model invariant fuzzing.
- **`CadraReactiveSubprojectTest` (8 tests)**: Cross-chain end-to-end simulation, system contract authentication, proxy authorization, and topic encoding.

---

## 4. Deployed Contracts (Unichain Sepolia & Reactive Lasna)

| Contract | Network | Address | Explorer Link |
| :--- | :--- | :--- | :--- |
| **CadraHook** | Unichain Sepolia (1301) | `0x6e00C53d3fc0a2b53B0FA6612303f7cE4B0BD0C0` | [Uniscan](https://sepolia.uniscan.xyz/address/0x6e00C53d3fc0a2b53B0FA6612303f7cE4B0BD0C0) |
| **Uniswap v4 PoolManager** | Unichain Sepolia (1301) | `0x29f2b190eacD76F0cBEC50bA669aab7F4600da4C` | [Uniscan](https://sepolia.uniscan.xyz/address/0x29f2b190eacD76F0cBEC50bA669aab7F4600da4C) |
| **Official Circle USDC (token0 / bondToken)** | Unichain Sepolia (1301) | `0x31d0220469e10c4E71834a79b1f276d740d3768F` | [Uniscan](https://sepolia.uniscan.xyz/address/0x31d0220469e10c4E71834a79b1f276d740d3768F) |
| **Mock WETH (token1)** | Unichain Sepolia (1301) | `0xB4AB6C3Ae39df89bA203F01ef08e39775Fe1F0c6` | [Uniscan](https://sepolia.uniscan.xyz/address/0xB4AB6C3Ae39df89bA203F01ef08e39775Fe1F0c6) |
| **CadraCallback** | Unichain Sepolia (1301) | `0x2687c7c2EDC5401C515C7364AB506cA9ecE55fE8` | [Uniscan](https://sepolia.uniscan.xyz/address/0x2687c7c2EDC5401C515C7364AB506cA9ecE55fE8) |
| **Reactive Callback Proxy** | Unichain Sepolia (1301) | `0x9299472A6399Fd1027ebF067571Eb3e3D7837FC4` | [Uniscan](https://sepolia.uniscan.xyz/address/0x9299472A6399Fd1027ebF067571Eb3e3D7837FC4) |
| **CadraReactive (Omni RSC)** | Reactive Lasna Omni (5318007) | `0xf937aee2e988557ba3774a8a41af349ef7112680` | [Reactscan](https://lasna.reactscan.net/address/0xf937aee2e988557ba3774a8a41af349ef7112680) |

> Read-only checks confirm that the Reactive contract subscribes to the listed hook, its callback recipient is the listed callback, and the callback points back to the hook. `BandLeft` subscription updated to new hook on Lasna (tx `0xb7515694...`). Live `BandLeft` event confirmed on Unichain Sepolia at block 69,110,328 (tx `0x12961816...`). Reactive relay in progress.

### On-Chain Transactions:
- **CadraReactive Deployed on Lasna Omni**: [`0xc229c642051e028ed5c4a2ea3516f9418f18e3895b5d229dff63805f461e63db`](https://lasna.reactscan.net/tx/0xc229c642051e028ed5c4a2ea3516f9418f18e3895b5d229dff63805f461e63db) (creates `0xf937aee2e988557ba3774a8a41af349ef7112680`)
- **CadraCallback Deployed on Unichain Sepolia** (historical; superseded): [`0x7835463a99ce65d0cbacc6fd3bd2b18f0015e705e6e0e7aac1375dd5d508dcf9`](https://sepolia.uniscan.xyz/tx/0x7835463a99ce65d0cbacc6fd3bd2b18f0015e705e6e0e7aac1375dd5d508dcf9) (creates historical callback; current callback is `0x2687c7c2EDC5401C515C7364AB506cA9ecE55fE8`)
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
| **Reactive Network** | `AbstractReactive`, `ISystemContract`, `SYSTEM.subscribe`, `SYSTEM.unsubscribe`, `SYSTEM.requestCallbackV_1_0` — cross-chain event subscription from Lasna (5318007) watching Unichain Sepolia (1301); autonomous `enforce()` and `settle()` callbacks delivered without a keeper bot | `contracts/reactive/src/CadraReactive.sol` (full integration); `contracts/reactive/src/CadraCallback.sol` (callback receiver) |
| **Circle USDC (Unichain Sepolia)** | Official Circle USDC (`0x31d0220469e10c4E71834a79b1f276d740d3768F`) used as `token0` and as the bond currency — curator posts USDC bond before depositors can enter; bond pays out in USDC on underperformance | `contracts/src/CadraHook.sol` — `createVault`, `settle`, `_settleSingleDelta`; bond denomination in `contracts/src/types/Vault.sol` |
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

### Manual Unichain Deployment:
```bash
forge script script/Deploy.s.sol --rpc-url https://sepolia.unichain.org --broadcast
```
