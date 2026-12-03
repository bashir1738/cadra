<p align="center">
  <img src="web/public/cadra/logo/cadra-logo-horizontal-white.svg" alt="Cadra Logo" width="400" />
</p>

<p align="center">
  <strong>Follow a curator. Pay only when they beat the Pace.</strong>
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-black.svg" alt="License: MIT" /></a>
  <a href="https://uniswap.org"><img src="https://img.shields.io/badge/Uniswap-v4%20Hook-black.svg" alt="Uniswap v4 Hook" /></a>
  <a href="https://unichain.org"><img src="https://img.shields.io/badge/Unichain-Sepolia%201301-black.svg" alt="Unichain Sepolia" /></a>
  <a href="https://reactive.network"><img src="https://img.shields.io/badge/Reactive-Network%20Lasna-black.svg" alt="Reactive Network" /></a>
  <a href="https://soliditylang.org/"><img src="https://img.shields.io/badge/Solidity-0.8.26-black.svg" alt="Solidity 0.8.26" /></a>
  <a href="contracts/"><img src="https://img.shields.io/badge/Foundry-86%2F86%20Passing-black.svg" alt="Foundry Tests" /></a>
  <a href="web/"><img src="https://img.shields.io/badge/Frontend-Next.js%2016-black.svg" alt="Next.js 16" /></a>
</p>

---

> **TESTNET ONLY**  
> Cadra is built for **Atrium Academy’s UHI11 Hookathon** (Theme: *Active Management and Curation*). The smart contracts and frontend operate live on **Unichain Sepolia (Chain ID: 1301)** and **Reactive Lasna (Chain ID: 5318007)**.

### Cadra

Cadra lets users follow a curator who manages Uniswap v4 liquidity. Followers deposit USDC, and fees are charged only when the vault beats the Pace, a passive full-range benchmark. The curator posts a USDC bond that pays followers when the vault finishes an epoch behind the Pace. Reactive Network is wired to enforce mandate breaches. End-to-end delivery of those callbacks is still being verified on testnet.

---

## Screenshots

<table>
  <tr>
    <td align="center"><strong>Vault Overview (Curator Studio)</strong></td>
    <td align="center"><strong>Discover Curators</strong></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/vault-overview.png" alt="Vault Overview" /></td>
    <td><img src="docs/screenshots/discover-curators.png" alt="Discover Curators" /></td>
  </tr>
  <tr>
    <td align="center"><strong>Reactive Safety Feed</strong></td>
    <td align="center"><strong>Curator Leaderboard</strong></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/reactive-safety-feed.png" alt="Reactive Safety Feed" /></td>
    <td><img src="docs/screenshots/curator-leaderboard.png" alt="Curator Leaderboard" /></td>
  </tr>
</table>

---

## 1. Live Testnet Deployments (Unichain Sepolia & Reactive Lasna Omni)

Cadra contracts are deployed and verified live across **Unichain Sepolia (1301)** and **Reactive Lasna Omni (5318007)**:

| Contract / Entity | Network | Address / Identifier | Explorer Link |
| :--- | :--- | :--- | :--- |
| **CadraHook** | Unichain Sepolia (1301) | `0x2Ef54A1fAB87Cbe2e61ed3368AFaC052587950c0` | [View on Uniscan](https://sepolia.uniscan.xyz/address/0x2Ef54A1fAB87Cbe2e61ed3368AFaC052587950c0) |
| **Uniswap v4 PoolManager** | Unichain Sepolia (1301) | `0x15D9BE392aF048F47aD6bf49dF0bC4E7962E1005` | [View on Uniscan](https://sepolia.uniscan.xyz/address/0x15D9BE392aF048F47aD6bf49dF0bC4E7962E1005) |
| **Mock USDC (token0 / bondToken)** | Unichain Sepolia (1301) | `0xa44ea7Df0E6b947e9ad2035fD2Dbf4628BbB02C5` | [View on Uniscan](https://sepolia.uniscan.xyz/address/0xa44ea7Df0E6b947e9ad2035fD2Dbf4628BbB02C5) |
| **Mock WETH (token1)** | Unichain Sepolia (1301) | `0xd12830e8F2ea28D3A9a2EFdc2041eF3a80F28560` | [View on Uniscan](https://sepolia.uniscan.xyz/address/0xd12830e8F2ea28D3A9a2EFdc2041eF3a80F28560) |
| **CadraCallback** | Unichain Sepolia (1301) | `0x51f8fa80DB0303f89C70c64B6d8ceC28815F6dAc` | [View on Uniscan](https://sepolia.uniscan.xyz/address/0x51f8fa80DB0303f89C70c64B6d8ceC28815F6dAc) |
| **Reactive Callback Proxy** | Unichain Sepolia (1301) | `0x9299472A6399Fd1027ebF067571Eb3e3D7837FC4` | [View on Uniscan](https://sepolia.uniscan.xyz/address/0x9299472A6399Fd1027ebF067571Eb3e3D7837FC4) |
| **CadraReactive (Omni RSC)** | Reactive Lasna Omni (5318007) | `0x41Cb68734009EA9d8147d7075BA2105D530249F6` | [View on Reactscan](https://lasna.reactscan.net/address/0x41Cb68734009EA9d8147d7075BA2105D530249F6) |
| **Reactive Omni System Contract** | Reactive Lasna Omni (5318007) | `0x8888888888888888888888888888888888888888` | [View on Reactscan](https://lasna.reactscan.net/address/0x8888888888888888888888888888888888888888) |

> Read-only checks confirm that the Reactive contract subscribes to the current hook and has this callback recipient configured; the callback's immutable hook also matches. A live `BandLeft` emission from the current hook is confirmed on-chain (see below); delivery of that event to `CadraReactive.react()` and the return callback into `CadraCallback.enforce()` have not yet been observed, so the full loop is not verified end-to-end.
>
> **Note on Mock USDC**: The deployed token is a `MockERC20`, not Circle's native USDC. Circle's Unichain Sepolia faucet caps dispenses at 20 USDC per request — insufficient for bond amounts and deposits at testnet scale. The mock token allows the in-app faucet to mint 10,000 USDC per click. Circle USDC integration is planned for mainnet. See the [FAQ](#9-faq) for details.

### Reactive Omni Architecture & Verification

1. **Omni Lasna Network Confirmation**:
   - **Network**: Reactive Lasna (Chain ID: `5318007`). Lasna completed the official migration to the **Omni fork** (CometBFT consensus, instant finality, ~1s block time, elimination of the legacy RVM).
   - **RPC Endpoint**: `https://lasna-rpc.rnk.dev/`
   - **Explorer**: `https://lasna.reactscan.net/`
   - **System Contract**: `0x8888888888888888888888888888888888888888` (Omni System Contract handling native event subscriptions and `requestCallbackV_1_0`).

2. **Callback Proxy & Multi-Layer Authorization**:
   - On Unichain Sepolia, cross-chain execution is invoked directly by the official Reactive **Callback Proxy** at `0x9299472A6399Fd1027ebF067571Eb3e3D7837FC4` (`msg.sender`).
   - `CadraCallback` enforces strict dual authentication:
     - `onlyServiceProvider`: Verifies that `msg.sender == callbackProxy` (`0x9299...7FC4`).
     - `onlyCallbackSender`: Verifies that the injected leading argument matches the authorized RSC address `0x41Cb68734009EA9d8147d7075BA2105D530249F6`. Calls from unauthorized proxies or unexpected reactive senders instantly revert (`NotAuthorized` / `CallbackNotAuthorized`).

3. **Contract Funding & Reserves**:
   - **`CadraReactive` (Lasna)**:
     - Contract balance: **`0.1 lREACT`** (funded at deployment).
     - System Contract gas reserve: **`1.3 lREACT`** deposited via `SYSTEM.depositTo(rscAddress)`:
       - Initial deposit (0.5 lREACT): [`0x807fbb22a6fe24da903482607fd2bb62fc6b4684da223467d6be539a2dce9fe1`](https://lasna.reactscan.net/tx/0x807fbb22a6fe24da903482607fd2bb62fc6b4684da223467d6be539a2dce9fe1)
       - Top-up deposit (0.8 lREACT): [`0xd2e519fac1102c5e967a46033e54af5ef2f89fa99f4870e2d5b6162c03b689e1`](https://lasna.reactscan.net/tx/0xd2e519fac1102c5e967a46033e54af5ef2f89fa99f4870e2d5b6162c03b689e1)
   - **`CadraCallback` (Unichain Sepolia)**:
     - Funded with **`0.003 ETH`** gas reserve in contract balance to cover any execution debt on the callback proxy via `_coverDebt()`.

### Live Reactive Cross-Chain Safety Transactions

**Confirmed with the current deployment:**

- **Live Uniswap v4 Swap Emitting `BandLeft` (Unichain Sepolia)**:
  - **Transaction Hash**: [`0x752896f65d3f096777263aa2645fd200142a812fecea532469f2e41c27c6a0b9`](https://sepolia.uniscan.xyz/tx/0x752896f65d3f096777263aa2645fd200142a812fecea532469f2e41c27c6a0b9)
  - **Block**: `68788251`
  - **Emitted Event**: `BandLeft(vaultId: 1, tick: -887272)` (Topic0: `0x6c356a6957ccf065fc59d3c74724e228c51994b9e42ae4c08e230a1918e8ddd0`) from `CadraHook` `0x2Ef54A1fAB87Cbe2e61ed3368AFaC052587950c0`
  - **Result**: Hook set `Vault 1.bandLeft = true` and cleared the active band mask; the flag is still set on-chain.
- **Omni `CadraReactive` Deployment on Lasna (5318007)**:
  - **Transaction Hash**: [`0xc229c642051e028ed5c4a2ea3516f9418f18e3895b5d229dff63805f461e63db`](https://lasna.reactscan.net/tx/0xc229c642051e028ed5c4a2ea3516f9418f18e3895b5d229dff63805f461e63db)
  - **Contract Address**: `0x41Cb68734009EA9d8147d7075BA2105D530249F6`
  - **Subscribed Events**: `BandLeft(uint256,int24)` and `EpochReady(uint256,uint256)` on Unichain Sepolia (Chain ID: `1301`) via Omni System Contract `0x8888888888888888888888888888888888888888`.

**Not yet confirmed:**

- Delivery of the `BandLeft` event above to `CadraReactive.react()` on Reactive Lasna, and the return callback into `CadraCallback.enforce()` on Unichain, have not been observed (`lastEnforceResult(1) = false`, `lastEnforceTimestamp(1) = 0` at time of writing). The end-to-end safety loop therefore remains unverified; only the origin event and the read-only wiring (listed above) are confirmed.

**Historical (earlier deployments, superseded — retained for reference):**

- **Earlier Swap Emitting `BandLeft` (Unichain Sepolia)**:
  - **Pool Liquidity Seeding Tx**: [`0x1f752a2dcfae5c09d4b4316b6b28e7a296b51a938132a7554f3429943c646a40`](https://sepolia.uniscan.xyz/tx/0x1f752a2dcfae5c09d4b4316b6b28e7a296b51a938132a7554f3429943c646a40)
  - **Live Swap Execution Tx**: [`0xbd90334f32e57cec739b548f9f7e5d3cb29acaaac1cb6f23373d26c3ffd24825`](https://sepolia.uniscan.xyz/tx/0xbd90334f32e57cec739b548f9f7e5d3cb29acaaac1cb6f23373d26c3ffd24825)
  - **Block**: `68360030`
  - **Emitted Event**: `BandLeft(vaultId: 1, tick: -198080)` (Topic0: `0x6c356a6957ccf065fc59d3c74724e228c51994b9e42ae4c08e230a1918e8ddd0`)
  - **Result**: Hook updated `Vault 1` (`bandLeft = true`), cleared active band mask, and notified Reactive Network via subscription.
- **`CadraCallback` Deployment on Unichain Sepolia (1301)**:
  - **Transaction Hash**: [`0x7835463a99ce65d0cbacc6fd3bd2b18f0015e705e6e0e7aac1375dd5d508dcf9`](https://sepolia.uniscan.xyz/tx/0x7835463a99ce65d0cbacc6fd3bd2b18f0015e705e6e0e7aac1375dd5d508dcf9)
  - **Contract Address**: `0xdcff832e039c3793bc16f419cca13258e2203b25` (historical callback; superseded by `0x51f8fa80DB0303f89C70c64B6d8ceC28815F6dAc`)
  - **Authorized Proxy**: `0x9299472A6399Fd1027ebF067571Eb3e3D7837FC4`
  - **Authorized Sender (RSC)**: `0x41Cb68734009EA9d8147d7075BA2105D530249F6`
- **Reactive Callback Recipient Linked on Lasna Omni**:
  - **Transaction Hash**: [`0x6ef362402205a8de616c9c6ea29fc5cfdfeec8f5ce2a25993f8200beb2fa8b22`](https://lasna-omni.reactscan.net/tx/0x6ef362402205a8de616c9c6ea29fc5cfdfeec8f5ce2a25993f8200beb2fa8b22)
  - **Recipient Configured**: `0xdcff832e039c3793bc16f419cca13258e2203b25` (historical recipient; superseded by `0x51f8fa80DB0303f89C70c64B6d8ceC28815F6dAc`)

### Live On-Chain Vault State & Transactions

**Current deployment (post bond-fix, 2 Dec 2026) — `CadraHook` `0x2Ef54A1fAB87Cbe2e61ed3368AFaC052587950c0`:**

- **Vault Creations (`createVault`)**:
  - [`0x21531a69ab8c893e5aad7128302796196cd10ed2bb9fe90e3f25ff7f42c10de6`](https://sepolia.uniscan.xyz/tx/0x21531a69ab8c893e5aad7128302796196cd10ed2bb9fe90e3f25ff7f42c10de6) — Block `69374458`
  - [`0x7a2249e69716e6ff9cf2799b3f2e8a4b5915592508006d01f0a3e797f85f1a7d`](https://sepolia.uniscan.xyz/tx/0x7a2249e69716e6ff9cf2799b3f2e8a4b5915592508006d01f0a3e797f85f1a7d) — Block `69374525`
  - [`0x8cce44ab659b4d116c3e9769be96f0b05c8c21b078d3c9ad747190765c68aa64`](https://sepolia.uniscan.xyz/tx/0x8cce44ab659b4d116c3e9769be96f0b05c8c21b078d3c9ad747190765c68aa64) — Block `69374821`
- **Bond Deposits (`postBond`)**:
  - [`0x3bc4d5d96f958bcdf3e4f7fd26210e16b626108bdc9ea8aa831a067148a56a79`](https://sepolia.uniscan.xyz/tx/0x3bc4d5d96f958bcdf3e4f7fd26210e16b626108bdc9ea8aa831a067148a56a79) — Block `69374868`
  - [`0xe0e0e64a2fb1388ef00522754626d54e58d9fb9c23fc5f45fb5928b86ef7ded3`](https://sepolia.uniscan.xyz/tx/0xe0e0e64a2fb1388ef00522754626d54e58d9fb9c23fc5f45fb5928b86ef7ded3) — Block `69374926`
  - [`0x25a085dca48f806ebc4ddf7af028d87d0814b6789dc02053b1ba13790100b71e`](https://sepolia.uniscan.xyz/tx/0x25a085dca48f806ebc4ddf7af028d87d0814b6789dc02053b1ba13790100b71e) — Block `69375026`
  - [`0xf259654b05b9650cc37012a0554bd9e17532e673563d60c1e276c0e6198003c2`](https://sepolia.uniscan.xyz/tx/0xf259654b05b9650cc37012a0554bd9e17532e673563d60c1e276c0e6198003c2) — Block `69375064`
  - [`0x79e4413726c641bc8cc0143ad530ad7bfbc4e3cf86b96aa11aa89645aacb8227`](https://sepolia.uniscan.xyz/tx/0x79e4413726c641bc8cc0143ad530ad7bfbc4e3cf86b96aa11aa89645aacb8227) — Block `69375104`
  - [`0x45104c5132bca8f7488beb917375f350eed8888fe795112edfc07842ed8e5e7e`](https://sepolia.uniscan.xyz/tx/0x45104c5132bca8f7488beb917375f350eed8888fe795112edfc07842ed8e5e7e) — Block `69375239`

**Historical (earlier deployment, pre bond-fix — retained for reference):**

- **Vault #1 Initialization**:
  - **Transaction Hash**: [`0xc3d2eb5619198640bfd17ae25bb924d34f8ada1faba475336f7fcbb4c661f0fa`](https://sepolia.uniscan.xyz/tx/0xc3d2eb5619198640bfd17ae25bb924d34f8ada1faba475336f7fcbb4c661f0fa)
  - **Block**: `68352027`
  - **Pool Configuration**: USDC / WETH, 3000 fee tier (0.30%), tickSpacing `60`.
  - **Mandate**: Allowed price band `[-69060, -46080]`, max concentration `5000` (50%), min range width `120`, max shortfall `500` (5%).
- **Collateral Bond Deposit**:
  - **USDC Approval Tx**: [`0x3b944a06d40c9c1d43ca7be850e9178a4e9f13f1ad3bbfd68c2d2ce3ade89a3d`](https://sepolia.uniscan.xyz/tx/0x3b944a06d40c9c1d43ca7be850e9178a4e9f13f1ad3bbfd68c2d2ce3ade89a3d)
  - **postBond Tx**: [`0xe6ae92fadf1738ef29416284bb351a91f2e96fd84d690dc9ac11d606f08ffeb7`](https://sepolia.uniscan.xyz/tx/0xe6ae92fadf1738ef29416284bb351a91f2e96fd84d690dc9ac11d606f08ffeb7)
  - **Bond Amount**: $5,000 USDC posted, unlocking $25,000 USDC follower managing capacity at the initial 5× multiplier.

---

## 2. Overview & Pitch

### The Problem
Managing concentrated liquidity on Uniswap v4 is too complex for passive users, so LPs delegate capital to active vault managers. However, traditional vault managers charge performance fees (typically 10–20%) on **any profit**—including market beta (token appreciation) and baseline swap fees that a passive full-range LP would have earned automatically without paying anyone.

Followers pay fees for market luck, and when a curator makes bad concentrated bets or gets picked off by toxic flow, followers absorb 100% of the downside while the curator loses nothing.

### The Solution: Cadra
**Cadra** is a Uniswap v4 hook that introduces an honest, on-chain benchmark: **The Pace**, guarded autonomously by **Reactive Network**.

1. **Honest Benchmark**: The Pace calculates exactly what followers' capital would have earned in a plain, full-range $(-\infty, +\infty)$ position in the same pool, including passive fee accrual.
2. **True Outperformance Fees**: Curators earn performance fees **only on the surplus value above the Pace**. If they simply match or lag the passive benchmark, they earn \$0.
3. **On-Chain Mandate Enforcement**: Curators publish immutable mandates (price corridors, minimum range widths, concentration limits). The hook **reverts any rebalancing transaction** that breaches these bounds.
4. **Reactive wiring for band breaches**: When pool price leaves a vault's mandate band, the hook emits `BandLeft`. `CadraReactive` on Reactive Lasna subscribes to that event and requests a callback to `CadraCallback` on Unichain Sepolia. The origin event and the read-only wiring are confirmed on-chain. End-to-end delivery is not yet verified (see Section 1).
5. **Anti-Sandwich Share Locking**: Follower shares are locked at deposit time based on TWAP sqrt price (`depositWithSlippage`), preventing front-running and settle-time sandwich attacks.
6. **Skin in the Game & Dynamic Capacity**: Curators post a USDC bond. If an epoch ends behind the Pace, the bond reimburses followers for the shortfall. A curator's capacity multiplier ($m \times \text{Bond}$) rises when they beat the Pace and drops when they fall behind.

### Why Reactive Network instead of a keeper bot

1. **No bot to run.** The subscription and callback are on-chain, so no off-chain service needs to stay online or be funded for gas.
2. **Fast block times.** Lasna's block time is roughly 0.7–1.0 seconds. Delivery latency to Unichain has not been measured on this deployment.
3. **Authenticated delivery.** Callbacks arrive only through Reactive's callback proxy and are checked against the pinned RSC address. Delivery on this deployment is not yet verified.

### How Uniswap v4 and Reactive Network Work Together

Cadra separates liquidity control from event-driven automation. **Uniswap v4 is the execution layer**: `CadraHook` owns the vault accounting and concentrated liquidity, validates curator mandates, maintains the Pace benchmark, and emits canonical events from the pool lifecycle. **Reactive Network is the observation and dispatch layer**: `CadraReactive` listens to those events on Reactive Lasna and requests an authenticated callback back to Unichain Sepolia.

The handoff works as follows:

1. A swap enters the Uniswap v4 `PoolManager`. CadraHook's `afterSwap` hook compares the observed price with each vault's permitted corridor.
2. When a vault leaves its corridor, CadraHook emits `BandLeft(vaultId, tick)`. At epoch boundaries, a permissionless signal emits `EpochReady(vaultId, epoch)`.
3. CadraReactive is subscribed to those two event topics through Reactive's system contract. Its `react()` function accepts only system-delivered logs from chain `1301` and the pinned hook address.
4. CadraReactive requests a callback to Unichain Sepolia. The callback payload is `enforce(address,uint256)` for a band breach or `settle(address,uint256)` for an epoch boundary; Reactive replaces the zero-address placeholder with the RSC identity.
5. CadraCallback accepts the request only from the authorized callback proxy and the pinned CadraReactive sender, then calls the hook. The hook performs the final state transition atomically: parking liquidity, settling the Pace result, processing withdrawals, and updating bond coverage.

This division keeps funds and protocol rules on Uniswap v4 while allowing Reactive Network to provide deterministic cross-chain monitoring and execution. Reactive never holds follower funds and cannot choose arbitrary vault actions; the hook remains the final authority over every state change.

---

## 3. Core Concepts

| Term | What It Means in Cadra |
| :--- | :--- |
| **Curator** | The liquidity strategist who manages active concentrated ranges within the pool. Posts a USDC bond and publishes a mandate. Cannot withdraw follower funds. |
| **Follower** | The depositor who supplies liquidity into a curator's vault and receives internal accounting shares. Pays a fee only when the curator beats the benchmark. |
| **Vault** | One curator's pooled capital. All follower deposits sit in hook-owned liquidity, so every curator rebalance applies to all followers in one atomic transaction. |
| **The Pace** | The on-chain benchmark: what the same initial capital would hold right now in a plain full-range position in the same pool, repriced at the current pool price, including fee growth since epoch start (see Section 5). |
| **Mandate** | The enforceable rules published for a vault: allowed price band $[\text{minTick}, \text{maxTick}]$, max concentration per range, min range width, and max shortfall before parking. |
| **Parking** | The automated circuit breaker. If a vault leaves its band AND its shortfall against the Pace exceeds the mandate's `maxShortfallBps` threshold, funds are deployed 100% into the full-range Pace position until settlement. |
| **Epoch** | The settlement cycle: 1 hour on testnet demo (7 days in production). |
| **Bond** | The curator's USDC collateral. Pays followers immediately if the vault finishes an epoch behind the Pace. |
| **Capacity** | The maximum capital a curator may manage: $\text{Bond} \times m$. Multiplier $m$ scales with verified track record (from $2\times$ to $20\times$). |
| **Deficit Carry** | Any shortfall exceeding the bond. Curators must make up this deficit in future epochs before earning fees again. |
| **Reactive Contracts** | `CadraReactive` watches the Uniswap v4 hook for rule breaches and epoch events. `CadraCallback` receives the authenticated request on Unichain and calls the hook to enforce safety or settle the vault. They automate actions; they never hold follower funds. |

---

## 4. Live On-Chain Frontend (No Dummy Data)

The Next.js 16 web application is wired directly to the live Unichain Sepolia smart contracts via **Privy** and **Wagmi**:

- **Real-Time On-Chain State**:
  The application reads `nextVaultId`, `getVault(id)`, `getVaultPositions(id)`, `getVaultValue(id)`, `getPaceValue(id)`, and `vaultFollowerShares(id, userAddress)` directly from `CadraHook` via RPC (`https://sepolia.unichain.org`).
- **Live Contract Execution**:
  Every button triggers real on-chain contract transactions with automated ERC-20 token approvals:
  - **Vault Creation**: `CadraHook.createVault(poolKey, perfFeeBps, mandate, initialBond)`
  - **Bond Posting**: `USDC.approve(...)` + `CadraHook.postBond(vaultId, amount)`
  - **Follower Deposits**: `USDC.approve(...)` + `CadraHook.deposit(vaultId, amount0, 0)`
  - **Follower Withdrawals**: `CadraHook.requestWithdraw(vaultId, shares)`
  - **Curator Vault Closure**: `CadraHook.closeVault(vaultId)` permanently stops new deposits/rebalances and unwinds active liquidity.
  - **Curator Bond Withdrawal**: `CadraHook.withdrawBond(vaultId, amount)` returns excess bond collateral after cooldown and follower claims.
  - **Rebalance**: `CadraHook.rebalance(vaultId, ranges)`
  - **Mandate Proposals**: `CadraHook.proposeMandate(vaultId, mandate)`
  - **Safety Triggers**: `CadraHook.enforce(vaultId)` and `CadraHook.settle(vaultId)`
- **Landing Page Direct-to-Dashboard Navigation**:
  Connecting any wallet (MetaMask, Coinbase, Rainbow, or Privy embedded wallet) on the landing page immediately routes the user to the active dashboard (`/follower/portfolio` or `/curator/overview`).
- **1-Click Testnet Faucet**:
  A built-in **"Faucet +10k USDC"** button in the header enables connected users to mint 10,000 mock USDC on Unichain Sepolia with 1 click to test vaults, deposits, and bonds without third-party dependencies.
- **Autonomous Event Subscription**:
  `createPublicClient` listens to on-chain `BandLeft`, `VaultCreated`, `BondChanged`, and `Settled` events in real-time, automatically synchronizing UI counters.

---

## 5. Mathematical Specifications

### The Pace Benchmark Math
All valuations are denominated in `token1` (e.g., USDC), and $P$ represents the time-weighted price of `token0` in `token1` derived from the hook's TWAP oracle.

At epoch start $t = 0$, with vault value $V_0$, the Pace's benchmark liquidity is fixed:
$$L_{\text{pace}} = \frac{V_0}{2\sqrt{P_0}}$$

At any subsequent time $t$ during the epoch, the Pace is worth:
$$V_{\text{pace}}(t) = 2 L_{\text{pace}}\sqrt{P_t} + L_{\text{pace}}\left(\Delta f_0 \, P_t + \Delta f_1\right)$$

Where:
- $\Delta f_0$ and $\Delta f_1$ represent the global fee growth since epoch start:
  $$\Delta f_0 = \frac{\text{feeGrowthGlobal0X128}(t) - \text{feeGrowthGlobal0X128}(0)}{2^{128}}$$
  $$\Delta f_1 = \frac{\text{feeGrowthGlobal1X128}(t) - \text{feeGrowthGlobal1X128}(0)}{2^{128}}$$
- $2 L_{\text{pace}}\sqrt{P_t}$ reflects the principal value of a full-range position under geometric mean pricing.

### Asymmetric Settlement Math
Let gap $g = V_{\text{vault}} - V_{\text{pace}}$, carried deficit $D$, curator fee rate $f$, bond $B$, and multiplier $m$:

#### Case 1: Ahead ($g \ge 0$)
The curator outperformed the passive benchmark. Carried deficits are recovered first before new fees are minted:
$$\text{fee} = f \cdot \max(0,\, g - D)$$
$$D \leftarrow \max(0,\, D - g)$$
$$m \leftarrow \min(20,\, m + 1)$$

#### Case 2: Behind ($g < 0$)
The curator underperformed the benchmark. The bond covers the shortfall directly to followers:
$$\text{payout} = \min(-g,\, B)$$
$$B \leftarrow B - \text{payout}$$
$$D \leftarrow D + (-g - \text{payout})$$
$$m \leftarrow \max(2,\, m - 2)$$

---

## 6. Multi-Chain Autonomous Architecture

```text
Unichain Sepolia (1301)                             Reactive Lasna (5318007)
┌──────────────────────────────────────────┐        ┌─────────────────────────────┐
│ CadraHook (Uniswap v4 Hook)              │        │ CadraReactive               │
│  - Hook-Owned Concentrated Liquidity     │───────►│  - SYSTEM.subscribe(...)    │
│  - Ring Buffer TWAP Oracle               │ logs   │  - react()                  │
│  - Emits: BandLeft, EpochReady           │        │  - SYSTEM.requestCallback() │
├──────────────────────────────────────────┤        └──────────────┬──────────────┘
│ CadraCallback                            │                       │
│  - Authenticated cross-chain executor    │◄──────────────────────┘
│  - enforce(vaultId) / settle(vaultId)    │ callback proxy
└──────────────────────────────────────────┘
```

1. **Autonomous Guard Loop**:
   - Swaps on Uniswap v4 are monitored in `afterSwap`.
   - If spot price leaves the mandate corridor, `BandLeft` is emitted.
   - `CadraReactive` on Lasna picks up the event and requests a callback.
   - `CadraCallback` on Unichain executes `enforce()`, freezing the curator and parking funds into full range.
2. **Autonomous Settlement Loop**:
   - When an epoch ends, an alarm triggers `signalEpochReady(vaultId)`.
   - `CadraReactive` receives the `EpochReady` log and dispatches a callback to `CadraCallback.settle(vaultId)`.
   - Pro-rata dual-token withdrawals (`token0` and `token1`) are executed, and fees or bond reimbursements settle.

---

## 7. Repository Structure

```text
cadra/
├── contracts/                   # Foundry Smart Contract Suite (Solidity 0.8.26)
│   ├── src/                     # CadraHook.sol, PaceLib, SettlementLib, MandateLib
│   ├── test/                    # 71 Unit, Invariant, and Fuzzing Tests (512 calls)
│   ├── script/                  # Deploy.s.sol, SeedDemo.s.sol, deploy_all.sh
│   ├── reactive/                # Reactive Network Subproject (Lasna 5318007)
│   │   ├── src/                 # CadraReactive.sol, CadraCallback.sol
│   │   ├── test/                # 15 Reactive & Cross-Chain Integration Tests
│   │   └── script/              # DeployReactive.s.sol
│   ├── AUDIT.md                 # Internal security review and threat model. Not externally audited; testnet-only.
│   ├── AUDIT_PACKAGE.md         # Audit Firm Engagement Scope (889 nSLOC)
│   ├── MIGRATION.md             # Protocol Migration & Incident Runbook
│   └── README.md                # Contracts documentation
├── web/                         # Next.js 16 Web Application (TypeScript, Tailwind)
│   ├── src/                     # Follower Portal, Curator Studio, Profile, Leaderboard, Simulator
│   ├── bots/                    # Swapper bot, curator swarm, epochAlarm.ts
│   └── README.md                # Frontend documentation
├── foundry.toml                 # Root Foundry configuration (Cancun, via-ir, optimizer)
└── README.md                    # Root Documentation (This file)
```

---

## 8. Getting Started

### Prerequisites
- [Foundry](https://getfoundry.sh/) (`forge`, `cast`, `anvil`)
- [Node.js](https://nodejs.org/) (v20+ or v24)
- [pnpm](https://pnpm.io/) (v10+)

### 1. Smart Contract Verification (86 Tests)
Run the core contracts test suite (71 tests):
```bash
cd contracts
forge test
```

Run the stateful invariant fuzzing suite (512 multi-actor calls):
```bash
forge test --match-test invariant
```

Run the Reactive cross-chain subproject suite (15 tests):
```bash
cd reactive
forge test
```

### 2. Multi-Chain Testnet Deployment
To deploy across both Unichain Sepolia (1301) and Reactive Lasna (5318007):
```bash
./contracts/script/deploy_all.sh
```

### 3. Launch the Web Application
```bash
cd web
pnpm install
pnpm run dev
```
Open [http://localhost:3000](http://localhost:3000) in your browser.

---

## 9. FAQ

**What is Cadra?**
Cadra is a Uniswap v4 hook that lets curators manage liquidity on behalf of depositors — with a USDC bond at stake, an on-chain mandate they cannot override, and autonomous enforcement if the strategy breaks down.

**What is a curator?**
A curator is a liquidity manager who creates a vault, posts a USDC bond, declares a tick range mandate, and actively rebalances positions inside that range to earn fees for depositors.

**What is a follower?**
A follower deposits USDC into a curator's vault and earns yield from the curator's LP strategy. If the curator underperforms the benchmark, the bond pays the shortfall directly to followers.

**What is the bond for?**
The bond is the curator's skin in the game. Each epoch, if the vault's value falls below the Pace benchmark, the bond covers the difference and pays it to followers. The deficit carries forward — the curator cannot reset it.

**What is the Pace benchmark?**
The Pace is what a passive full-range LP would hold today — the vault's starting value repriced at the current pool price. It is the minimum bar a curator must beat.

**What happens if a curator's vault leaves the mandate range?**
The hook emits a `BandLeft` event. Reactive is designed to deliver an `enforce()` callback to the hook. If the vault's shortfall against the Pace exceeds the mandate's `maxShortfallBps`, the curator is frozen and funds move to the full-range Pace position. If the shortfall is below the threshold, `enforce()` returns with no state change. Live delivery is still being verified on Unichain Sepolia.

**Is my deposit safe?**
Deposits are protected by the curator's bond, the mandate (which prevents the curator from taking positions outside their declared range), and the TWAP-based anti-sandwich deposit locking. No custody risk — funds stay in the Uniswap v4 PoolManager at all times.

**What is USDC used for?**
USDC is the bond currency and the primary deposit token (token0 in the pool). Curators post USDC bonds before depositors can enter, and bond payouts to depositors are made in USDC.

**Why is Mock USDC used instead of Circle USDC?**
Circle's official Unichain Sepolia faucet is capped at **20 USDC per request**. That ceiling is too low for real bond amounts and follower deposits during hackathon testing — a typical demo bond alone requires hundreds of USDC. A `MockERC20` (`0xa44ea7Df0E6b947e9ad2035fD2Dbf4628BbB02C5`) is used instead; it exposes a public `mint()` function so the in-app **"Faucet +10k USDC"** button can dispense 10,000 tokens per click. Full integration with Circle's production USDC (via CCTP and the official Unichain Mainnet contract) is planned for the mainnet deployment. The hook's bond and settlement logic is token-agnostic — switching to Circle USDC requires only a contract address change at deploy time.

**How do I withdraw?**
Queue a withdrawal from the follower dashboard. At the next epoch settlement, your pro-rata share of both token0 (USDC) and token1 is released from idle balances.

**What does the Reactive contract do?**
`CadraReactive.sol` lives on Reactive Lasna and watches Unichain Sepolia for two events: `BandLeft` (tick left the mandate range) and `EpochReady` (epoch is due for settlement). When either fires, Reactive is designed to deliver `enforce()` or `settle()` to the hook on Unichain — no human trigger, no keeper bot.

**Why use Reactive Network instead of a keeper bot?**
A keeper bot must be running 24/7, funded for gas, and given a profit incentive to act. If it goes down, enforcement stops. Reactive Network is a chain — the subscription is on-chain and enforcement fires as reliably as a block confirmation. There is no single point of failure.

**Does Cadra use any off-chain infrastructure?**
Band-breach enforcement is designed to run through Reactive, with no keeper bot. Epoch settlement needs one call to `signalEpochReady(vaultId)`. Anyone can make that call, and `epochAlarm.ts` is a convenience script for it. Vault metadata is stored on Filebase/IPFS. The `web/bots/` directory contains test and demo tooling, not production dependencies.

**How much does the protocol charge?**
Cadra takes 1% of the excess profit above Pace each epoch (`protocolFeeBps = 100`). Curators set their own performance fee up to a maximum of 30%. Nothing is charged when the vault does not beat the benchmark.

---

## 10. License

Distributed under the [MIT License](LICENSE).
