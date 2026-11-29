// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

import {Script, console2} from "forge-std/Script.sol";
import {IPoolManager} from "@uniswap/v4-core/src/interfaces/IPoolManager.sol";
import {PoolKey} from "@uniswap/v4-core/src/types/PoolKey.sol";
import {Currency, CurrencyLibrary} from "@uniswap/v4-core/src/types/Currency.sol";
import {IHooks} from "@uniswap/v4-core/src/interfaces/IHooks.sol";
import {TickMath} from "@uniswap/v4-core/src/libraries/TickMath.sol";
import {StateLibrary} from "@uniswap/v4-core/src/libraries/StateLibrary.sol";
import {PoolId, PoolIdLibrary} from "@uniswap/v4-core/src/types/PoolId.sol";
import {SwapParams} from "@uniswap/v4-core/src/types/PoolOperation.sol";
import {PoolSwapTest} from "@uniswap/v4-core/src/test/PoolSwapTest.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {MockERC20} from "../src/mocks/MockERC20.sol";
import {CadraHook} from "../src/CadraHook.sol";
import {Mandate, Range} from "../src/types/Mandate.sol";

/// @notice Part 2: subscription is now updated to the new hook.
///         Bring tick back to operating range, create vault, arm band mask, then fire BandLeft.
contract TriggerReactive2Script is Script {
    using PoolIdLibrary for PoolKey;
    using CurrencyLibrary for Currency;

    address constant HOOK         = 0x6e00C53d3fc0a2b53B0FA6612303f7cE4B0BD0C0;
    address constant POOL_MANAGER = 0x29f2b190eacD76F0cBEC50bA669aab7F4600da4C;
    address constant USDC         = 0x31d0220469e10c4E71834a79b1f276d740d3768F;
    address constant WETH         = 0xB4AB6C3Ae39df89bA203F01ef08e39775Fe1F0c6;

    function run() external {
        uint256 deployerKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(deployerKey);

        PoolKey memory key = PoolKey({
            currency0: Currency.wrap(USDC),
            currency1: Currency.wrap(WETH),
            fee: 3000,
            tickSpacing: 60,
            hooks: IHooks(HOOK)
        });
        PoolId poolId = key.toId();
        CadraHook hook = CadraHook(HOOK);

        vm.startBroadcast(deployerKey);

        MockERC20(WETH).mint(deployer, 1_000_000 * 1e18);
        IERC20(USDC).approve(HOOK, type(uint256).max);
        IERC20(WETH).approve(HOOK, type(uint256).max);

        PoolSwapTest swapRouter = new PoolSwapTest(IPoolManager(POOL_MANAGER));
        IERC20(USDC).approve(address(swapRouter), type(uint256).max);
        IERC20(WETH).approve(address(swapRouter), type(uint256).max);

        (, int24 startTick,,) = StateLibrary.getSlot0(IPoolManager(POOL_MANAGER), poolId);
        console2.log("Start tick:", startTick);

        // 1. Sweep tick DOWN to -198000 (within normal USDC/WETH range, no active liquidity crossed).
        //    zeroForOne=true moves tick downward; 0 active liquidity → 0 token cost.
        int24 targetTick = -198000;
        swapRouter.swap(
            key,
            SwapParams({
                zeroForOne: true,
                amountSpecified: -1,
                sqrtPriceLimitX96: TickMath.getSqrtPriceAtTick(targetTick) + 1
            }),
            PoolSwapTest.TestSettings({takeClaims: false, settleUsingBurn: false}),
            ""
        );
        (, int24 midTick,,) = StateLibrary.getSlot0(IPoolManager(POOL_MANAGER), poolId);
        console2.log("After sweep-down tick:", midTick);

        // 2. Create vault 2 with a narrow mandate centered on -198000.
        //    Bond: $5 USDC (5e6).
        Mandate memory mandate = Mandate({
            minTick: -198120,
            maxTick: -197880,
            maxConcentrationBps: 10000,
            minRangeWidth: 60,
            maxShortfallBps: 100
        });
        uint256 vaultId = hook.createVault(key, 2000, mandate, 5 * 1e6);
        console2.log("Created vault:", vaultId);

        // 3. Arm band mask (liquidity=0 → no token transfer required).
        Range[] memory ranges = new Range[](1);
        ranges[0] = Range({tickLower: -198120, tickUpper: -197880, liquidity: 0});
        hook.rebalance(vaultId, ranges);
        console2.log("Band mask:", hook.poolActiveBandMask(poolId));

        // 4. Sweep tick UP past -197880 (upper mandate bound).
        //    0 active liquidity → 0 cost. BandLeft fires in afterSwap.
        swapRouter.swap(
            key,
            SwapParams({
                zeroForOne: false,
                amountSpecified: -1,
                sqrtPriceLimitX96: TickMath.MAX_SQRT_PRICE - 1
            }),
            PoolSwapTest.TestSettings({takeClaims: false, settleUsingBurn: false}),
            ""
        );

        (, int24 finalTick,,) = StateLibrary.getSlot0(IPoolManager(POOL_MANAGER), poolId);
        console2.log("Final tick:", finalTick);
        console2.log("bandLeft set:", hook.getVault(vaultId).bandLeft);
        console2.log("Active mask (0 = cleared by BandLeft handler):", hook.poolActiveBandMask(poolId));

        vm.stopBroadcast();
    }
}
