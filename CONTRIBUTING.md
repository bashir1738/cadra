# Contributing to Cadra

Thank you for your interest in contributing. This guide walks you through getting the full project running locally — smart contracts and frontend.

---

## Prerequisites

Make sure you have these installed before starting:

| Tool | Version | Install |
|---|---|---|
| [Foundry](https://getfoundry.sh/) | Latest | `curl -L https://foundry.paradigm.xyz \| bash` |
| [Node.js](https://nodejs.org/) | v20+ | Via [nvm](https://github.com/nvm-sh/nvm) or direct download |
| [pnpm](https://pnpm.io/) | v10+ | `npm install -g pnpm` |
| Git | Any | Pre-installed on most systems |

---

## 1. Clone the Repo

```bash
git clone https://github.com/bashir1738/cadra.git
cd cadra
```

---

## 2. Smart Contracts Setup

### Install dependencies

```bash
cd contracts
forge install
```

### Configure environment

```bash
cp .env.example .env
```

Open `contracts/.env` and fill in:

```
DEPLOYER_PRIVATE_KEY=your_private_key_here   # must have testnet ETH on Unichain Sepolia
```

All contract addresses (hook, pool manager, tokens, callback, reactive) are already pre-filled in the example — no changes needed unless you're deploying fresh contracts.

### Run the test suite

```bash
# Full test suite (70 tests)
forge test

# With verbose output
forge test -vvv

# Stateful invariant fuzzing only
forge test --match-test invariant

# Reactive cross-chain subproject
cd reactive
forge test
```

All 70 tests should pass with 0 failures.

---

## 3. Frontend Setup

### Install dependencies

```bash
cd web
pnpm install
```

### Configure environment

```bash
cp .env.example .env.local
```

Open `web/.env.local` and fill in the required keys:

| Variable | Where to get it |
|---|---|
| `NEXT_PUBLIC_PRIVY_APP_ID` | [privy.io](https://privy.io) → create an app |
| `PRIVY_APP_SECRET` | Same Privy dashboard |
| `NEXT_PUBLIC_WALLETCONNECT_PROJECT_ID` | [cloud.reown.com](https://cloud.reown.com) → create a project |
| `FILEBASE_ACCESS_KEY` / `FILEBASE_SECRET_KEY` | [filebase.com](https://filebase.com) → Keys → Create Access Key |
| `FILEBASE_BUCKET_NAME` | Create a bucket named `cadra-vaults` (or any name) |

All contract addresses (`NEXT_PUBLIC_HOOK_ADDRESS`, etc.) are already pre-filled — they point to the live testnet deployment on Unichain Sepolia.

### Start the dev server

```bash
pnpm run dev
```

Open [http://localhost:3000](http://localhost:3000) in your browser.

---

## 4. Networks

The project runs on two testnets:

| Network | Chain ID | RPC | Explorer |
|---|---|---|---|
| Unichain Sepolia | 1301 | `https://sepolia.unichain.org` | [sepolia.uniscan.xyz](https://sepolia.uniscan.xyz) |
| Reactive Lasna | 5318007 | `https://lasna-rpc.rnk.dev/` | [lasna.reactscan.net](https://lasna.reactscan.net) |

To use the app you need testnet ETH on Unichain Sepolia for gas, and testnet USDC (`0x31d0220469e10c4E71834a79b1f276d740d3768F`) to deposit or post a bond.

---

## 5. Project Structure

```
cadra/
├── contracts/              # Foundry smart contracts
│   ├── src/
│   │   ├── CadraHook.sol       # Main Uniswap v4 hook
│   │   ├── CadraCallback.sol   # Reactive callback receiver
│   │   └── lib/                # MandateLib, PaceLib, SettlementLib, TwapOracle
│   ├── test/               # Foundry tests (unit, fuzz, invariant)
│   ├── script/             # Deploy and interaction scripts
│   └── reactive/           # CadraReactive.sol (Lasna cross-chain RSC)
│
├── web/                    # Next.js frontend
│   ├── src/
│   │   ├── app/            # Next.js routes (follower, curator, leaderboard, simulator)
│   │   ├── components/     # UI components
│   │   ├── context/        # CadraContext (wagmi, Privy, contract reads)
│   │   └── config/         # Contract addresses, chain config
│   └── bots/               # Autonomous bot scripts (swapper, curator, keeper)
│
├── ARCHITECTURE.md         # System diagrams and flow documentation
└── README.md               # Full project documentation
```

---

## 6. Making Changes

- Smart contract changes → run `forge test` before submitting
- Frontend changes → run `pnpm run dev` and test in browser
- Keep contract addresses in `web/src/config/contracts.ts` in sync with `.env.example` files if you redeploy

---

## 7. Getting Help

- Open an issue on [GitHub](https://github.com/bashir1738/cadra/issues)
- Follow updates on [X @use_cadra](https://x.com/use_cadra)
