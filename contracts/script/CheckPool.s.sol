// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

import {Script, console} from "forge-std/Script.sol";
import {IPoolManager} from "@uniswap/v4-core/src/interfaces/IPoolManager.sol";
import {PoolKey} from "@uniswap/v4-core/src/types/PoolKey.sol";
import {Currency} from "@uniswap/v4-core/src/types/Currency.sol";
import {IHooks} from "@uniswap/v4-core/src/interfaces/IHooks.sol";
import {StateLibrary} from "@uniswap/v4-core/src/libraries/StateLibrary.sol";
import {PoolId, PoolIdLibrary} from "@uniswap/v4-core/src/types/PoolId.sol";
import {CadraHook} from "../src/CadraHook.sol";

contract CheckPoolScript is Script {
    using PoolIdLibrary for PoolKey;

    address constant HOOK = 0x2Ef54A1fAB87Cbe2e61ed3368AFaC052587950c0;
    address constant POOL_MANAGER = 0x15D9BE392aF048F47aD6bf49dF0bC4E7962E1005;
    address constant TOKEN0 = 0xa44ea7Df0E6b947e9ad2035fD2Dbf4628BbB02C5; // Circle USDC
    address constant TOKEN1 = 0xd12830e8F2ea28D3A9a2EFdc2041eF3a80F28560; // WETH

    function run() external view {
        PoolKey memory key = PoolKey({
            currency0: Currency.wrap(TOKEN0),
            currency1: Currency.wrap(TOKEN1),
            fee: 3000,
            tickSpacing: 60,
            hooks: IHooks(HOOK)
        });

        PoolId poolId = key.toId();
        console.log("PoolId:");
        console.logBytes32(PoolId.unwrap(poolId));

        (uint160 sqrtPriceX96, int24 tick, uint24 protocolFee, uint24 lpFee) =
            StateLibrary.getSlot0(IPoolManager(POOL_MANAGER), poolId);

        console.log("Slot0 sqrtPriceX96:", sqrtPriceX96);
        console.log("Slot0 tick:", tick);

        CadraHook hook = CadraHook(HOOK);
        console.log("Next Vault ID:", hook.nextVaultId());
    }
}
