import { unichainSepolia } from "viem/chains";

export const UNICHAIN_SEPOLIA_CHAIN_ID = 1301;
export const REACTIVE_LASNA_CHAIN_ID = 5318007;

export const CONTRACT_ADDRESSES = {
  hook: (process.env.NEXT_PUBLIC_HOOK_ADDRESS || "0x2Ef54A1fAB87Cbe2e61ed3368AFaC052587950c0") as `0x${string}`,
  poolManager: (process.env.NEXT_PUBLIC_POOL_MANAGER_ADDRESS || "0x15D9BE392aF048F47aD6bf49dF0bC4E7962E1005") as `0x${string}`,
  token0: (process.env.NEXT_PUBLIC_TOKEN0 || "0xa44ea7Df0E6b947e9ad2035fD2Dbf4628BbB02C5") as `0x${string}`, // USDC (MockERC20)
  token1: (process.env.NEXT_PUBLIC_TOKEN1 || "0xd12830e8F2ea28D3A9a2EFdc2041eF3a80F28560") as `0x${string}`, // WETH (MockERC20)
  callback: (process.env.NEXT_PUBLIC_CALLBACK_ADDRESS || "0x51f8fa80DB0303f89C70c64B6d8ceC28815F6dAc") as `0x${string}`,
  reactive: (process.env.NEXT_PUBLIC_REACTIVE_ADDRESS || "0x41Cb68734009EA9d8147d7075BA2105D530249F6") as `0x${string}`,
  reactiveProxy: "0x9299472A6399Fd1027ebF067571Eb3e3D7837FC4" as `0x${string}`,
  reactiveSystem: "0x8888888888888888888888888888888888888888" as `0x${string}`,
} as const;

export const UNISWAP_V4_POOL_KEY = {
  currency0: CONTRACT_ADDRESSES.token0,
  currency1: CONTRACT_ADDRESSES.token1,
  fee: 3000,
  tickSpacing: 60,
  hooks: CONTRACT_ADDRESSES.hook,
} as const;

export const NETWORK_CONFIG = {
  chain: unichainSepolia,
  chainId: UNICHAIN_SEPOLIA_CHAIN_ID,
  chainName: "Unichain Sepolia",
  rpcUrl: "https://sepolia.unichain.org",
  explorerUrl: "https://sepolia.uniscan.xyz",
  nativeCurrency: { name: "Ether", symbol: "ETH", decimals: 18 },
} as const;

export const REACTIVE_NETWORK_CONFIG = {
  chainId: REACTIVE_LASNA_CHAIN_ID,
  chainName: "Reactive Lasna Omni",
  rpcUrl: "https://lasna-rpc.rnk.dev/",
  explorerUrl: "https://lasna-omni.reactscan.net",
  nativeCurrency: { name: "Reactive", symbol: "REACT", decimals: 18 },
} as const;
