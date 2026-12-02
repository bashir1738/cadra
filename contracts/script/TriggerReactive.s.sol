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

/// @notice Minimal script: creates a vault, arms the band monitor, then swaps out of the mandate corridor.
///         Emits BandLeft → triggers CadraReactive → delivers enforce() callback via Reactive Network.
contract TriggerReactiveScript is Script {
    using PoolIdLibrary for PoolKey;
    using CurrencyLibrary for Currency;

    address constant HOOK         = 0x2Ef54A1fAB87Cbe2e61ed3368AFaC052587950c0;
    address constant POOL_MANAGER = 0x15D9BE392aF048F47aD6bf49dF0bC4E7962E1005;
    address constant USDC         = 0xa44ea7Df0E6b947e9ad2035fD2Dbf4628BbB02C5;
    address constant WETH         = 0xd12830e8F2ea28D3A9a2EFdc2041eF3a80F28560;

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

        // Mint WETH (we control the mock)
        MockERC20(WETH).mint(deployer, 1_000_000 * 1e18);
        IERC20(USDC).approve(HOOK, type(uint256).max);
        IERC20(WETH).approve(HOOK, type(uint256).max);

        // 1. Create vault — bond is USDC (6 decimals). Use $5 (5e6).
        //    Mandate: narrow corridor so a single swap exits it.
        Mandate memory mandate = Mandate({
            minTick: -198180,
            maxTick: -198060,
            maxConcentrationBps: 10000,
            minRangeWidth: 60,
            maxShortfallBps: 100
        });
        uint256 vaultId = hook.createVault(key, 2000, mandate, 5 * 1e6);
        console2.log("Created vault:", vaultId);

        // 2. Rebalance with liquidity=0 to arm the active band mask (no token transfer needed).
        Range[] memory ranges = new Range[](1);
        ranges[0] = Range({tickLower: -198180, tickUpper: -198060, liquidity: 0});
        hook.rebalance(vaultId, ranges);
        console2.log("Band mask armed:", hook.poolActiveBandMask(poolId));

        // 3. Deploy a swap router and push price far above the upper mandate tick (-198060).
        //    zeroForOne=false (sell WETH, buy USDC) moves the tick upward.
        //    With 0 active liquidity in the crossed region, slot0.tick still updates.
        PoolSwapTest swapRouter = new PoolSwapTest(IPoolManager(POOL_MANAGER));
        IERC20(WETH).approve(address(swapRouter), type(uint256).max);

        swapRouter.swap(
            key,
            SwapParams({
                zeroForOne: false,
                amountSpecified: -1,                       // exact input: 1 wei WETH
                sqrtPriceLimitX96: TickMath.MAX_SQRT_PRICE - 1
            }),
            PoolSwapTest.TestSettings({takeClaims: false, settleUsingBurn: false}),
            ""
        );

        (, int24 newTick,,) = StateLibrary.getSlot0(IPoolManager(POOL_MANAGER), poolId);
        console2.log("Post-swap tick:", newTick);
        console2.log("bandLeft set:", hook.getVault(vaultId).bandLeft);
        console2.log("Active mask after:", hook.poolActiveBandMask(poolId));

        vm.stopBroadcast();
    }
}
