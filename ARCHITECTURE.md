# Cadra — Architecture & User Flow

## Overview

Cadra is a Uniswap v4 hook that adds a bond-backed accountability layer to curated liquidity. Two roles interact with the platform: **Curators** who manage LP strategies, and **Followers** who deposit behind them. A third actor — **Reactive Network** — enforces strategy compliance autonomously, cross-chain.

---

## System Components

```
┌─────────────────────────────────────────────────────────────────┐
│                        UNICHAIN SEPOLIA (1301)                  │
│                                                                 │
│  ┌──────────────┐    ┌──────────────────────────────────────┐  │
│  │   Curator    │    │           CadraHook.sol              │  │
│  │  (EOA/Safe)  │───▶│  createVault / rebalance / settle    │  │
│  └──────────────┘    │  beforeSwap / afterSwap              │  │
│                       │  depositWithSlippage / withdraw      │  │
│  ┌──────────────┐    └──────────────┬───────────────────────┘  │
│  │   Follower   │                   │                           │
│  │  (EOA/Safe)  │───▶ deposit ──────┘  emits BandLeft          │
│  └──────────────┘                   │   EpochReady             │
│                                     ▼                           │
│                       ┌──────────────────────────┐             │
│                       │  Uniswap v4 PoolManager  │             │
│                       │  (flash accounting)       │             │
│                       └──────────────────────────┘             │
│                                                                 │
│  ┌────────────────────────────────────────────────────────┐    │
│  │                  CadraCallback.sol                      │    │
│  │  enforce(vaultId) / settle(vaultId)                     │    │
│  │  Called by Reactive Network via proxy                   │    │
│  └────────────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────────────┘
                              ▲
                              │  cross-chain callback
                              │
┌─────────────────────────────────────────────────────────────────┐
│                    REACTIVE LASNA (5318007)                      │
│                                                                 │
│  ┌────────────────────────────────────────────────────────┐    │
│  │                  CadraReactive.sol                      │    │
│  │  Subscribes to BandLeft + EpochReady on chain 1301      │    │
│  │  react(log) → SYSTEM.requestCallbackV_1_0(enforce)      │    │
│  └────────────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────────────┘
```

---

## Curator Flow

```
1. DEPLOY VAULT
   Curator calls createVault(mandate, bondAmount)
   │
   ├── mandate: tick range [tickLower, tickUpper], concentration cap
   ├── bondAmount: USDC locked as collateral (minimum enforced)
   └── Hook stores vault state, opens epoch

2. REBALANCE
   Curator calls rebalance(vaultId, ranges[])
   │
   ├── beforeSwap hook validates each range is within mandate
   ├── Flash accounting: sync → transfer → settle via PoolManager
   └── Idle tokens remain in hook until next rebalance

3. EPOCH SETTLEMENT
   Anyone calls settle(vaultId) after epoch ends
   │
   ├── Compares vaultValue vs paceValue (full-range benchmark)
   ├── AHEAD → curator multiplier increases (more of next epoch's fees)
   └── BEHIND → bond pays shortfall to followers, deficit carries forward

4. CLOSE VAULT
   Curator calls closeVault(vaultId)
   │
   ├── Unwinds all active ranges
   ├── Followers queue withdrawals
   └── Curator recovers excess bond after follower claims
```

---

## Follower Flow

```
1. EXPLORE VAULTS
   Browse /follower/explore
   │
   └── See curator mandates, bond posted, multiplier score, track record

2. DEPOSIT
   Follower calls depositWithSlippage(vaultId, amount, minSharesOut)
   │
   ├── Shares locked at TWAP price (anti-sandwich)
   ├── minSharesOut enforces slippage tolerance
   └── Follower receives vault shares proportional to deposit

3. EARN
   Each epoch, curator manages positions
   │
   ├── If curator beats Pace → fees distributed, multiplier grows
   └── If curator misses Pace → bond covers shortfall automatically

4. WITHDRAW
   Follower queues withdrawal
   │
   ├── Pro-rata unwind of token0 + token1
   └── Paid out from idle balances after next rebalance or vault close
```

---

## Autonomous Enforcement Flow (Reactive Network)

```
Pool tick moves outside curator's mandate range
         │
         ▼
CadraHook.afterSwap emits:
  BandLeft(vaultId, currentTick)
         │
         ▼
Reactive Lasna detects event on Unichain Sepolia
  (CadraReactive.react() fires within ~1 second)
         │
         ▼
SYSTEM.requestCallbackV_1_0 → CadraCallback.enforce(vaultId)
         │
         ├── vaultVal < paceVal AND shortfall ≥ maxShortfallBps?
         │       YES → isFrozen = true, timesParked++
         │             all funds moved to full-range benchmark LP
         └──     NO  → returns false cleanly, no revert
```

No keeper bot for band enforcement. Epoch settlement requires a permissionless `signalEpochReady()` call (anyone can send it); `epochAlarm.ts` is a convenience script. No profit incentive. No single point of failure.

---

## What CadraReactive.sol Does

`CadraReactive.sol` is deployed on Reactive Lasna (chain 5318007). It is a Reactive Smart Contract (RSC) — a contract that runs autonomously in response to on-chain events on other chains, without any human trigger.

**Two subscriptions:**

| Event | Topic Hash | What it triggers |
|---|---|---|
| `BandLeft(uint256,int24)` | `0x6c356a69...` | `enforce(vaultId)` — freeze curator if shortfall exceeds `maxShortfallBps` |
| `EpochReady(uint256)` | (epoch signal) | `settle(vaultId)` — close the epoch and distribute results |

**How it works step by step:**
```
1. At deploy time, CadraReactive calls SYSTEM.subscribe(chainId=1301, contractAddr=hook, topic=BandLeft)
2. When a matching log arrives on Unichain Sepolia, the Reactive network fires react(log) on Lasna
3. react() decodes the vaultId from the log data
4. It calls SYSTEM.requestCallbackV_1_0(chainId=1301, callbackRecipient, gasLimit, payload)
5. The Reactive bridge delivers enforce(vaultId) to CadraCallback.sol on Unichain Sepolia
6. CadraCallback forwards the call to CadraHook.enforce(vaultId)
```

**Why this matters:** Without Reactive Network, `enforce()` would need a keeper bot — an off-chain process that must be running 24/7, funded for gas, and incentivised to act. Reactive eliminates all of that. The enforcement guarantee is baked into the protocol itself.

---

## Data & Storage Architecture

```
CadraHook storage
├── vaults[vaultId]        → Vault struct (bond, epoch, multiplier, isFrozen)
├── mandates[vaultId]      → Mandate struct (tickLower, tickUpper, maxConcentration)
├── ranges[vaultId][]      → active Range[] (tickLower, tickUpper, liquidity)
├── shares[vaultId][addr]  → follower share balances
├── twapOracle[poolId]     → 256-slot ring buffer (tick, timestamp)
└── idleBalances[vaultId]  → token0/token1 not yet deployed to ranges

Offchain (Filebase / IPFS)
└── vault metadata CID     → name, description, strategy notes (linked at createVault)
```

---

## Contract Addresses (Unichain Sepolia)

| Contract | Address |
|---|---|
| CadraHook | `0x6e00C53d3fc0a2b53B0FA6612303f7cE4B0BD0C0` |
| PoolManager | `0x29f2b190eacD76F0cBEC50bA669aab7F4600da4C` |
| CadraCallback | `0x2687c7c2EDC5401C515C7364AB506cA9ecE55fE8` |
| CadraReactive (Lasna) | `0xf937aee2e988557ba3774a8a41af349ef7112680` |
| Circle USDC (bond token) | `0x31d0220469e10c4E71834a79b1f276d740d3768F` |
