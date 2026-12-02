/**
 * Cadra Bot Configuration
 * Loads environment variables or provides local Anvil testnet defaults.
 * NEVER commit real private keys.
 */

export interface BotConfig {
  rpcUrl: string;
  hookAddress: `0x${string}`;
  poolManagerAddress: `0x${string}`;
  token0: `0x${string}`;
  token1: `0x${string}`;
  swapperPrivateKey: `0x${string}`;
  keeperPrivateKey: `0x${string}`;
  curatorPrivateKeys: {
    tight: `0x${string}`;
    wide: `0x${string}`;
    lazy: `0x${string}`;
    reckless: `0x${string}`;
  };
}

export function getConfig(): BotConfig {
  return {
    rpcUrl: process.env.RPC_URL || process.env.NEXT_PUBLIC_RPC_URL || "https://sepolia.unichain.org",
  hookAddress: (process.env.HOOK_ADDRESS || process.env.NEXT_PUBLIC_HOOK_ADDRESS || "0x2Ef54A1fAB87Cbe2e61ed3368AFaC052587950c0") as `0x${string}`,
    poolManagerAddress: (process.env.POOL_MANAGER_ADDRESS || process.env.NEXT_PUBLIC_POOL_MANAGER_ADDRESS || "0x15D9BE392aF048F47aD6bf49dF0bC4E7962E1005") as `0x${string}`,
    token0: (process.env.TOKEN0 || process.env.NEXT_PUBLIC_TOKEN0 || "0xa44ea7Df0E6b947e9ad2035fD2Dbf4628BbB02C5") as `0x${string}`,
    token1: (process.env.TOKEN1 || process.env.NEXT_PUBLIC_TOKEN1 || "0xd12830e8F2ea28D3A9a2EFdc2041eF3a80F28560") as `0x${string}`,
    // Bot accounts on Unichain Sepolia (loaded from environment)
    swapperPrivateKey: (process.env.SWAPPER_PRIVATE_KEY || process.env.DEPLOYER_PRIVATE_KEY || "0x0000000000000000000000000000000000000000000000000000000000000000") as `0x${string}`,
    keeperPrivateKey: (process.env.KEEPER_PRIVATE_KEY || process.env.DEPLOYER_PRIVATE_KEY || "0x0000000000000000000000000000000000000000000000000000000000000000") as `0x${string}`,
    curatorPrivateKeys: {
      tight: (process.env.CURATOR_TIGHT_KEY || "0x0000000000000000000000000000000000000000000000000000000000000000") as `0x${string}`,
      wide: (process.env.CURATOR_WIDE_KEY || "0x0000000000000000000000000000000000000000000000000000000000000000") as `0x${string}`,
      lazy: (process.env.CURATOR_LAZY_KEY || "0x0000000000000000000000000000000000000000000000000000000000000000") as `0x${string}`,
      reckless: (process.env.CURATOR_RECKLESS_KEY || "0x0000000000000000000000000000000000000000000000000000000000000000") as `0x${string}`,
    },
  };
}
