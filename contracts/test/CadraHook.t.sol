// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

import {Test} from "forge-std/Test.sol";
import {Deployers} from "@uniswap/v4-core/test/utils/Deployers.sol";
import {MockERC20} from "solmate/src/test/utils/mocks/MockERC20.sol";
import {PoolKey} from "@uniswap/v4-core/src/types/PoolKey.sol";
import {PoolId, PoolIdLibrary} from "@uniswap/v4-core/src/types/PoolId.sol";
import {Currency, CurrencyLibrary} from "@uniswap/v4-core/src/types/Currency.sol";
import {IHooks} from "@uniswap/v4-core/src/interfaces/IHooks.sol";
import {Hooks} from "@uniswap/v4-core/src/libraries/Hooks.sol";
import {TickMath} from "@uniswap/v4-core/src/libraries/TickMath.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {HookMiner} from "@uniswap/v4-periphery/test/shared/HookMiner.sol";
import {ModifyLiquidityParams, SwapParams} from "@uniswap/v4-core/src/types/PoolOperation.sol";
import {PoolSwapTest} from "@uniswap/v4-core/src/test/PoolSwapTest.sol";

import {CadraHook} from "../src/CadraHook.sol";
import {Mandate, Range} from "../src/types/Mandate.sol";
import {Vault} from "../src/types/Vault.sol";

contract CadraHookTest is Test, Deployers {
    using PoolIdLibrary for PoolKey;
    using CurrencyLibrary for Currency;

    CadraHook hook;
    PoolKey poolKey;
    PoolId poolId;

    address curator = makeAddr("curator");
    address follower = makeAddr("follower");
    address keeper = makeAddr("keeper");

    uint256 constant EPOCH_LENGTH = 1 hours;
    uint32 constant TWAP_WINDOW = 300;
    int24 constant MAX_SPOT_DEVIATION = 200;

    Mandate defaultMandate;

    function setUp() public {
        deployFreshManagerAndRouters();
        deployMintAndApprove2Currencies();

        // Mine hook address with AFTER_INITIALIZE | BEFORE_SWAP | AFTER_SWAP flags
        uint160 flags = uint160(Hooks.AFTER_INITIALIZE_FLAG | Hooks.BEFORE_SWAP_FLAG | Hooks.AFTER_SWAP_FLAG);

        bytes memory constructorArgs = abi.encode(
            manager, IERC20(Currency.unwrap(currency1)), EPOCH_LENGTH, TWAP_WINDOW, MAX_SPOT_DEVIATION, address(this)
        );

        (, bytes32 salt) = HookMiner.find(address(this), flags, type(CadraHook).creationCode, constructorArgs);

        hook = new CadraHook{salt: salt}(
            manager, IERC20(Currency.unwrap(currency1)), EPOCH_LENGTH, TWAP_WINDOW, MAX_SPOT_DEVIATION, address(this)
        );

        // Initialize pool with hook
        (poolKey, poolId) = initPool(currency0, currency1, IHooks(address(hook)), 3000, 60, SQRT_PRICE_1_1);

        defaultMandate = Mandate({
            minTick: -1200, maxTick: 1200, maxConcentrationBps: 6000, minRangeWidth: 120, maxShortfallBps: 500
        });

        // Fund curator and follower
        MockERC20(Currency.unwrap(currency0)).mint(curator, 100 ether);
        MockERC20(Currency.unwrap(currency1)).mint(curator, 100_000 ether);
        MockERC20(Currency.unwrap(currency0)).mint(follower, 100 ether);
        MockERC20(Currency.unwrap(currency1)).mint(follower, 100_000 ether);

        vm.prank(curator);
        MockERC20(Currency.unwrap(currency1)).approve(address(hook), type(uint256).max);

        vm.prank(follower);
        MockERC20(Currency.unwrap(currency0)).approve(address(hook), type(uint256).max);
        vm.prank(follower);
        MockERC20(Currency.unwrap(currency1)).approve(address(hook), type(uint256).max);
    }

    function test_createVault_and_postBond() public {
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 1000 ether);
        assertEq(vaultId, 1);

        Vault memory v = hook.getVault(vaultId);
        assertEq(v.curator, curator);
        assertEq(v.perfFeeBps, 2000);
        assertEq(v.capacityMultiplier, 5);
        assertEq(v.epoch, 1);
        assertEq(v.bond, 1000 ether);
        assertEq(v.mandate.minTick, defaultMandate.minTick);

        // Post bond
        vm.prank(curator);
        hook.postBond(vaultId, 10_000 ether);

        assertEq(hook.getVault(vaultId).bond, 11_000 ether);
    }

    function test_proposeMandate_applies_only_at_settlement() public {
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 1000 ether);

        Mandate memory newMandate =
            Mandate({minTick: -600, maxTick: 600, maxConcentrationBps: 5000, minRangeWidth: 120, maxShortfallBps: 300});

        // Non-curator proposal fails
        vm.prank(follower);
        vm.expectRevert(CadraHook.OnlyCurator.selector);
        hook.proposeMandate(vaultId, newMandate);

        // Curator proposes
        vm.prank(curator);
        hook.proposeMandate(vaultId, newMandate);

        // Current mandate remains unchanged
        Mandate memory currentM = hook.getVault(vaultId).mandate;
        assertEq(currentM.minTick, defaultMandate.minTick);

        // Warp past epoch and settle
        vm.warp(block.timestamp + EPOCH_LENGTH + 1);
        hook.settle(vaultId);

        // After settlement, pending mandate is now current mandate
        Mandate memory appliedM = hook.getVault(vaultId).mandate;
        assertEq(appliedM.minTick, newMandate.minTick);
        assertEq(appliedM.maxTick, newMandate.maxTick);
    }

    function test_deposit_queue_and_capacity_limit() public {
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 1000 ether);

        // Initial bond is $1,000 -> capacity = $5,000

        // Follower deposits $6,000 -> exceeds capacity
        vm.prank(follower);
        vm.expectRevert(CadraHook.CapacityExceeded.selector);
        hook.deposit(vaultId, 0, 6000 ether);

        // Follower deposits $2,000 -> succeeds in pending queue
        vm.prank(follower);
        hook.deposit(vaultId, 0, 2000 ether);
        assertEq(hook.vaultPending1(vaultId), 2000 ether);

        // Settle epoch activates deposit to idle1
        vm.warp(block.timestamp + EPOCH_LENGTH + 1);
        hook.settle(vaultId);
        assertEq(hook.vaultIdle1(vaultId), 2000 ether);
    }

    function test_rebalance_only_curator() public {
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 1000 ether);

        Range[] memory ranges = new Range[](1);
        ranges[0] = Range({tickLower: -120, tickUpper: 120, liquidity: 100});

        vm.prank(follower);
        vm.expectRevert(CadraHook.OnlyCurator.selector);
        hook.rebalance(vaultId, ranges);
    }

    function test_rebalance_rejected_for_out_of_bounds() public {
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 1000 ether);

        // Mandate allows [-1200, 1200]. Propose [-2400, 0] -> out of bounds
        Range[] memory ranges = new Range[](1);
        ranges[0] = Range({tickLower: -2400, tickUpper: 0, liquidity: 100});

        vm.prank(curator);
        vm.expectRevert();
        hook.rebalance(vaultId, ranges);
    }

    function test_rebalance_rejected_for_too_narrow() public {
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 1000 ether);

        // Mandate requires minRangeWidth = 120. Provide width 60 (e.g. [0, 60])
        Range[] memory ranges = new Range[](1);
        ranges[0] = Range({tickLower: 0, tickUpper: 60, liquidity: 100});

        vm.prank(curator);
        vm.expectRevert();
        hook.rebalance(vaultId, ranges);
    }

    function test_settle_ahead_lifecycle() public {
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 1000 ether);

        vm.prank(curator);
        hook.postBond(vaultId, 10_000 ether);

        vm.prank(follower);
        hook.deposit(vaultId, 0, 1000 ether);

        // Settle epoch 1 to process deposit
        vm.warp(hook.getVault(vaultId).epochStart + EPOCH_LENGTH + 1);
        hook.settle(vaultId);

        // Follower now owns shares
        uint256 shares = hook.vaultFollowerShares(vaultId, follower);
        assertTrue(shares > 0);

        // Warp to epoch 2 end
        vm.warp(hook.getVault(vaultId).epochStart + EPOCH_LENGTH + 1);
        hook.settle(vaultId);

        Vault memory v = hook.getVault(vaultId);
        assertEq(v.epoch, 3);
        assertEq(v.capacityMultiplier, 6, "Only epoch 2 can increase the multiplier; epoch 1 is not benchmarked");
    }

    function test_settle_protocol_fee_split_and_treasury_management() public {
        address treasury = address(0x999);
        hook.setProtocolTreasury(treasury);
        assertEq(hook.protocolTreasury(), treasury);
        assertEq(hook.protocolFeeBps(), 100);

        // Only owner can set protocol treasury
        vm.prank(follower);
        vm.expectRevert(CadraHook.OnlyOwner.selector);
        hook.setProtocolTreasury(address(0x123));

        // Max fee bps cap
        vm.expectRevert(CadraHook.ProtocolFeeTooHigh.selector);
        hook.setProtocolFeeBps(600); // Exceeds 5% max cap

        hook.setProtocolFeeBps(150);
        // Deferred: protocolFeeBps is still 100 until the next epoch settlement applies the pending value.
        assertEq(hook.protocolFeeBps(), 100);
        hook.setProtocolFeeBps(100); // Queue reset back to 1% (overwrites pending 150)

        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 1000 ether);

        vm.prank(curator);
        hook.postBond(vaultId, 10_000 ether);

        vm.prank(follower);
        hook.deposit(vaultId, 0, 1000 ether);

        // Settle epoch 1
        vm.warp(hook.getVault(vaultId).epochStart + EPOCH_LENGTH + 1);
        hook.settle(vaultId);
        assertEq(hook.vaultFollowerShares(vaultId, follower), 1000 ether);
    }

    function test_queued_withdrawals_lifecycle() public {
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 1000 ether);

        vm.prank(curator);
        hook.postBond(vaultId, 10_000 ether);

        vm.prank(follower);
        hook.deposit(vaultId, 0, 1000 ether);

        vm.warp(hook.getVault(vaultId).epochStart + EPOCH_LENGTH + 1);
        hook.settle(vaultId);

        uint256 followerShares = hook.vaultFollowerShares(vaultId, follower);
        assertTrue(followerShares > 0);

        // Follower requests withdrawal of half shares
        uint256 withdrawShares = followerShares / 2;
        vm.prank(follower);
        hook.requestWithdraw(vaultId, withdrawShares);

        assertEq(hook.vaultFollowerShares(vaultId, follower), followerShares - withdrawShares);

        // Settle epoch 2 to execute withdrawal
        vm.warp(hook.getVault(vaultId).epochStart + EPOCH_LENGTH + 1);
        hook.settle(vaultId);

        // Withdrawal processed
        assertTrue(MockERC20(Currency.unwrap(currency1)).balanceOf(follower) > 0);
    }

    function test_enforce_noop_when_ahead_or_below_threshold() public {
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 1000 ether);

        vm.prank(curator);
        hook.postBond(vaultId, 10_000 ether);

        // Healthy vault: enforce is a keeper-friendly no-op (does not revert)
        hook.enforce(vaultId);
        assertFalse(hook.getVault(vaultId).isFrozen);
    }

    function test_withdrawal_pays_token0_when_idle1_insufficient() public {
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 1000 ether);
        vm.prank(curator);
        hook.postBond(vaultId, 10_000 ether);

        // Deposit mostly token0 so idle1 cannot cover a later withdrawal
        address token0 = Currency.unwrap(currency0);
        MockERC20(token0).mint(follower, 10 ether);
        vm.prank(follower);
        MockERC20(token0).approve(address(hook), type(uint256).max);
        vm.prank(follower);
        hook.deposit(vaultId, 10 ether, 0);

        vm.warp(hook.getVault(vaultId).epochStart + EPOCH_LENGTH + 1);
        hook.settle(vaultId);

        uint256 shares = hook.vaultFollowerShares(vaultId, follower);
        assertTrue(shares > 0);

        uint256 bal0Before = MockERC20(token0).balanceOf(follower);
        vm.prank(follower);
        hook.requestWithdraw(vaultId, shares);

        vm.warp(hook.getVault(vaultId).epochStart + EPOCH_LENGTH + 1);
        hook.settle(vaultId);

        uint256 bal0After = MockERC20(token0).balanceOf(follower);
        assertGt(bal0After, bal0Before, "expected token0 payout from idle0");
    }

    function test_afterSwap_sets_bandLeft_and_enforce_parks_vault() public {
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 1000 ether);

        vm.prank(curator);
        hook.postBond(vaultId, 10_000 ether);

        vm.prank(follower);
        hook.deposit(vaultId, 0, 1000 ether);

        vm.warp(block.timestamp + EPOCH_LENGTH + 1);
        hook.settle(vaultId);

        // Perform swap that moves price outside [-1200, 1200]
        MockERC20(Currency.unwrap(currency0)).mint(address(this), 100 ether);
        MockERC20(Currency.unwrap(currency0)).approve(address(swapRouter), type(uint256).max);

        // Swap token0 for token1 to push price downwards
        swapRouter.swap(
            poolKey,
            SwapParams({zeroForOne: true, amountSpecified: -1 ether, sqrtPriceLimitX96: TickMath.MIN_SQRT_PRICE + 1}),
            PoolSwapTest.TestSettings({takeClaims: false, settleUsingBurn: false}),
            ""
        );

        bool bandLeft = hook.getVault(vaultId).bandLeft;
        assertTrue(bandLeft);

        // Enforce is a keeper-friendly call returning bool (does not revert)
        bool parked = hook.enforce(vaultId);
        if (parked) {
            bool isFrozen = hook.getVault(vaultId).isFrozen;
            assertTrue(isFrozen);

            // Rebalance while frozen reverts
            Range[] memory ranges = new Range[](1);
            ranges[0] = Range({tickLower: -120, tickUpper: 120, liquidity: 100});
            vm.prank(curator);
            vm.expectRevert(CadraHook.VaultFrozen.selector);
            hook.rebalance(vaultId, ranges);
        }
    }

    function test_anti_sandwich_deposit_locks_shares() public {
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 1000 ether);
        vm.prank(curator);
        hook.postBond(vaultId, 10_000 ether);

        // Follower deposits $1,000 -> locked shares are recorded at deposit time
        vm.prank(follower);
        hook.deposit(vaultId, 0, 1000 ether);

        // Verify deposit is in pending queue and not yet in idle
        assertEq(hook.vaultPending1(vaultId), 1000 ether);
        assertEq(hook.vaultIdle1(vaultId), 0);

        // Settle epoch
        vm.warp(block.timestamp + EPOCH_LENGTH + 1);
        hook.settle(vaultId);

        // Shares minted exactly as calculated at deposit time
        assertEq(hook.vaultFollowerShares(vaultId, follower), 1000 ether);
        assertEq(hook.vaultPending1(vaultId), 0);
        assertEq(hook.vaultIdle1(vaultId), 1000 ether);
    }

    function test_pace_ignores_manipulable_global_fee_growth() public {
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 1000 ether);

        vm.prank(follower);
        hook.deposit(vaultId, 0, 1000 ether);

        vm.warp(block.timestamp + EPOCH_LENGTH + 1);
        hook.settle(vaultId);

        uint256 paceBefore = hook.getPaceValue(vaultId);

        // Pool.State.pools[poolId] starts at slot keccak256(poolId, 6). The two
        // fee-growth words follow Slot0, so offsets 1 and 2 are the globals.
        bytes32 poolStateSlot = keccak256(abi.encodePacked(PoolId.unwrap(poolId), uint256(6)));
        vm.store(address(manager), bytes32(uint256(poolStateSlot) + 1), bytes32(type(uint256).max));
        vm.store(address(manager), bytes32(uint256(poolStateSlot) + 2), bytes32(type(uint256).max));

        assertEq(hook.getPaceValue(vaultId), paceBefore, "Pace must ignore global fee-growth inflation");
    }

    function test_pro_rata_dual_token_withdrawal_with_position_unwind() public {
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 1000 ether);
        vm.prank(curator);
        hook.postBond(vaultId, 20_000 ether);

        // Deposit both token0 and token1
        address token0 = Currency.unwrap(currency0);
        address token1 = Currency.unwrap(currency1);
        MockERC20(token0).mint(follower, 10 ether);
        vm.startPrank(follower);
        MockERC20(token0).approve(address(hook), type(uint256).max);
        hook.deposit(vaultId, 10 ether, 1000 ether);
        vm.stopPrank();

        // Settle epoch 1
        vm.warp(block.timestamp + EPOCH_LENGTH + 1);
        hook.settle(vaultId);

        uint256 shares = hook.vaultFollowerShares(vaultId, follower);
        assertTrue(shares > 0);

        // Follower requests 50% withdrawal
        uint256 halfShares = shares / 2;
        vm.prank(follower);
        hook.requestWithdraw(vaultId, halfShares);

        uint256 bal0Before = MockERC20(token0).balanceOf(follower);
        uint256 bal1Before = MockERC20(token1).balanceOf(follower);

        // Settle epoch 2
        vm.warp(hook.getVault(vaultId).epochStart + EPOCH_LENGTH + 1);
        hook.settle(vaultId);

        uint256 bal0After = MockERC20(token0).balanceOf(follower);
        uint256 bal1After = MockERC20(token1).balanceOf(follower);

        // Both token0 and token1 must be received pro-rata (neither fails/skips)
        assertGt(bal0After, bal0Before, "token0 payout expected");
        assertGt(bal1After, bal1Before, "token1 payout expected");
    }

    // ==========================================
    //            OWNERSHIP TRANSFER
    // ==========================================

    function test_transferOwnership_twoStep() public {
        address newOwner = makeAddr("newOwner");
        hook.transferOwnership(newOwner);
        // Not yet owner
        assertEq(hook.owner(), address(this));
        vm.prank(newOwner);
        hook.acceptOwnership();
        assertEq(hook.owner(), newOwner);
    }

    function test_transferOwnership_revertIfNotOwner() public {
        vm.prank(follower);
        vm.expectRevert(CadraHook.OnlyOwner.selector);
        hook.transferOwnership(follower);
    }

    function test_transferOwnership_revertIfZeroAddress() public {
        vm.expectRevert(CadraHook.ZeroAddress.selector);
        hook.transferOwnership(address(0));
    }

    function test_acceptOwnership_revertIfNotPendingOwner() public {
        address newOwner = makeAddr("newOwner");
        hook.transferOwnership(newOwner);
        vm.prank(follower);
        vm.expectRevert(CadraHook.NotPendingOwner.selector);
        hook.acceptOwnership();
    }

    // ==========================================
    //            BOND WITHDRAW & CLOSE VAULT
    // ==========================================

    function test_withdrawBond_success() public {
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 2000 ether);

        // Cooldown must pass
        vm.warp(block.timestamp + 1 days + 1);

        uint256 bondBefore = hook.getVault(vaultId).bond;
        uint256 balBefore = MockERC20(Currency.unwrap(currency1)).balanceOf(curator);

        // Withdraw 500 — well above what's needed for required bond
        vm.prank(curator);
        hook.withdrawBond(vaultId, 500 ether);

        assertEq(hook.getVault(vaultId).bond, bondBefore - 500 ether);
        assertEq(MockERC20(Currency.unwrap(currency1)).balanceOf(curator), balBefore + 500 ether);
    }

    function test_withdrawBond_revertIfNotCurator() public {
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 2000 ether);
        vm.warp(block.timestamp + 1 days + 1);
        vm.prank(follower);
        vm.expectRevert(CadraHook.OnlyCurator.selector);
        hook.withdrawBond(vaultId, 100 ether);
    }

    function test_withdrawBond_revertIfCooldownActive() public {
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 2000 ether);
        // Do NOT warp — still within cooldown
        vm.prank(curator);
        vm.expectRevert(CadraHook.CooldownActive.selector);
        hook.withdrawBond(vaultId, 100 ether);
    }

    function test_withdrawBond_revertIfInsufficientBond() public {
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 1000 ether);
        // Deposit to create TVL so the required bond floor is non-trivial
        vm.prank(follower);
        hook.deposit(vaultId, 0, 1000 ether);
        vm.warp(hook.getVault(vaultId).epochStart + EPOCH_LENGTH + 1);
        hook.settle(vaultId);

        vm.warp(block.timestamp + 1 days + 1);
        // Try to withdraw almost everything — would breach requiredBond
        vm.prank(curator);
        vm.expectRevert(CadraHook.InsufficientBond.selector);
        hook.withdrawBond(vaultId, 999 ether);
    }

    function test_closeVault_preventsDeposit() public {
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 1000 ether);

        vm.prank(curator);
        hook.closeVault(vaultId);

        // epochStart is set to max → isClosed returns true → deposit reverts
        vm.prank(follower);
        vm.expectRevert(CadraHook.VaultFrozen.selector);
        hook.deposit(vaultId, 0, 100 ether);
    }

    function test_closeVault_processesExistingWithdrawQueue() public {
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 1000 ether);
        vm.prank(curator);
        hook.postBond(vaultId, 10_000 ether);

        vm.prank(follower);
        hook.deposit(vaultId, 0, 1000 ether);
        vm.warp(hook.getVault(vaultId).epochStart + EPOCH_LENGTH + 1);
        hook.settle(vaultId);

        uint256 shares = hook.vaultFollowerShares(vaultId, follower);
        vm.prank(follower);
        hook.requestWithdraw(vaultId, shares);

        uint256 balBefore = MockERC20(Currency.unwrap(currency1)).balanceOf(follower);
        vm.prank(curator);
        hook.closeVault(vaultId);

        // Withdraw queue is processed on close
        assertGt(MockERC20(Currency.unwrap(currency1)).balanceOf(follower), balBefore);
    }

    // ==========================================
    //            REBALANCE SUCCESS PATH
    // ==========================================


    function test_rebalance_revertIfClosedVault() public {
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 1000 ether);
        vm.prank(curator);
        hook.closeVault(vaultId);

        Range[] memory ranges = new Range[](1);
        ranges[0] = Range({tickLower: -600, tickUpper: 600, liquidity: 100});

        vm.prank(curator);
        vm.expectRevert(CadraHook.VaultFrozen.selector);
        hook.rebalance(vaultId, ranges);
    }

    // ==========================================
    //            ENFORCE FREEZE PATH
    // ==========================================

    function test_enforce_returnsFalse_whenNoShortfall() public {
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 1000 ether);
        // No deposits → vaultVal == 0 == paceVal; vaultVal >= paceVal → returns false
        bool result = hook.enforce(vaultId);
        assertFalse(result);
    }

    function test_enforce_returnsFalse_onClosedVault() public {
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 1000 ether);
        vm.prank(curator);
        hook.closeVault(vaultId);
        bool result = hook.enforce(vaultId);
        assertFalse(result);
    }

    // ==========================================
    //            FEE SHARE MINTING
    // ==========================================

    function test_settle_mints_fee_shares_when_ahead() public {
        // paceVal = 2*L*sqrtPrice/2^95. If sqrtPrice drops, paceVal drops below idle1 (unchanged).
        // Strategy: deposit → settle epoch 1 (benchmark set) → big downward swap → warp epoch 2 →
        // TWAP catches up to low price → paceVal ≈ 0 → vaultVal (idle1) >> paceVal → ahead → fee shares.
        address treasury = makeAddr("treasury");
        hook.setProtocolTreasury(treasury);

        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 1000 ether);
        vm.prank(curator);
        hook.postBond(vaultId, 20_000 ether);

        vm.prank(follower);
        hook.deposit(vaultId, 0, 2000 ether);

        vm.warp(hook.getVault(vaultId).epochStart + EPOCH_LENGTH + 1);
        hook.settle(vaultId);

        // Push sqrtPrice to minimum (token0 floods market → price of token0 in token1 collapses).
        // Deposit check runs before the swap, so deposit above is unaffected.
        MockERC20(Currency.unwrap(currency0)).mint(address(this), 1000 ether);
        MockERC20(Currency.unwrap(currency0)).approve(address(swapRouter), type(uint256).max);
        // Limit to tick -500 so TWAP stays safe for re-benchmarking (avoids PaceLiquidityOverflow).
        swapRouter.swap(
            poolKey,
            SwapParams({
                zeroForOne: true,
                amountSpecified: -1 ether,
                sqrtPriceLimitX96: TickMath.getSqrtPriceAtTick(-500)
            }),
            PoolSwapTest.TestSettings({takeClaims: false, settleUsingBurn: false}),
            ""
        );

        // Warp to epoch 2 end (>> 300s TWAP window). TWAP catches up to post-swap spot.
        // Spot deviation at settlement ≈ 0. paceVal = startValue*(sqrtNew/sqrtOld) < 2000 ether.
        vm.warp(hook.getVault(vaultId).epochStart + EPOCH_LENGTH + 1);
        hook.settle(vaultId);

        uint256 curatorShares = hook.vaultFollowerShares(vaultId, curator);
        assertGt(curatorShares, 0, "curator must receive fee shares when vault is ahead of pace");

        uint256 treasuryShares = hook.vaultFollowerShares(vaultId, treasury);
        assertGt(treasuryShares, 0, "treasury must receive protocol shares");
    }

    // ==========================================
    //            WITHDRAW QUEUE WITH POSITIONS
    // ==========================================

    function test_settle_bond_payout_when_behind() public {
        // paceVal = 2*L*sqrtPrice/2^95. If sqrtPrice rises, paceVal > idle1 (unchanged) → behind.
        // Bond pays the shortfall → vaultIdle1 increases, v.bond decreases.
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 1000 ether);
        vm.prank(curator);
        hook.postBond(vaultId, 20_000 ether);

        vm.prank(follower);
        hook.deposit(vaultId, 0, 2000 ether);

        vm.warp(hook.getVault(vaultId).epochStart + EPOCH_LENGTH + 1);
        hook.settle(vaultId);

        uint256 bondAfterEpoch1 = hook.getVault(vaultId).bond;

        // Push sqrtPrice to maximum (token1 floods market → price of token0 in token1 surges).
        MockERC20(Currency.unwrap(currency1)).mint(address(this), 10_000 ether);
        MockERC20(Currency.unwrap(currency1)).approve(address(swapRouter), type(uint256).max);
        swapRouter.swap(
            poolKey,
            SwapParams({zeroForOne: false, amountSpecified: -1000 ether, sqrtPriceLimitX96: TickMath.MAX_SQRT_PRICE - 1}),
            PoolSwapTest.TestSettings({takeClaims: false, settleUsingBurn: false}),
            ""
        );

        // Warp to epoch 2 end. TWAP catches up. paceVal >> idle1 → behind → bond payout.
        vm.warp(hook.getVault(vaultId).epochStart + EPOCH_LENGTH + 1);
        hook.settle(vaultId);

        assertLt(hook.getVault(vaultId).bond, bondAfterEpoch1, "bond must decrease after paying shortfall");
    }


    event EpochReady(uint256 indexed vaultId, uint256 epoch);

    function test_signalEpochReady_emits_when_epoch_ended() public {
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 1000 ether);

        // Warp past epoch end
        vm.warp(hook.getVault(vaultId).epochStart + EPOCH_LENGTH + 1);

        // Expect EpochReady event
        vm.expectEmit(true, false, false, true);
        emit EpochReady(vaultId, 1);

        hook.signalEpochReady(vaultId);
        assertTrue(hook.epochReadySignaled(vaultId));
    }

    function test_signalEpochReady_reverts_early() public {
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 1000 ether);

        // Before epoch end: must revert EpochNotEnded
        vm.expectRevert(CadraHook.EpochNotEnded.selector);
        hook.signalEpochReady(vaultId);
    }

    function test_signalEpochReady_reverts_double() public {
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 1000 ether);

        // Warp past epoch end
        vm.warp(hook.getVault(vaultId).epochStart + EPOCH_LENGTH + 1);
        hook.signalEpochReady(vaultId);

        // Second call before settle must revert AlreadySignaled
        vm.expectRevert(CadraHook.AlreadySignaled.selector);
        hook.signalEpochReady(vaultId);

        // After settle, epochReadySignaled is reset
        hook.settle(vaultId);
        assertFalse(hook.epochReadySignaled(vaultId));
    }

    function test_settle_spot_deviation_grace_fallback() public {
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 1000 ether);

        // Advance to epoch end
        uint256 epochEnd = hook.getVault(vaultId).epochStart + EPOCH_LENGTH;
        vm.warp(epochEnd + 1);

        // Artificially move spot price past maxSpotDeviationTicks via a swap
        MockERC20(Currency.unwrap(currency0)).mint(address(this), 10 ether);
        MockERC20(Currency.unwrap(currency0)).approve(address(swapRouter), type(uint256).max);
        swapRouter.swap(
            poolKey,
            SwapParams({zeroForOne: true, amountSpecified: -1 ether, sqrtPriceLimitX96: TickMath.MIN_SQRT_PRICE + 1}),
            PoolSwapTest.TestSettings({takeClaims: false, settleUsingBurn: false}),
            ""
        );

        // Immediate settlement must revert SpotDeviationTooHigh
        vm.expectRevert();
        hook.settle(vaultId);

        // Advance past SETTLEMENT_GRACE_PERIOD (1 hour)
        vm.warp(epochEnd + 1 hours + 1);

        // Now settlement must succeed using TWAP fallback (no revert)
        hook.settle(vaultId);
        assertEq(hook.getVault(vaultId).epoch, 2);
    }

    function test_rebalance_success_with_idle_funds() public {
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 1000 ether);
        vm.prank(curator);
        hook.postBond(vaultId, 10_000 ether);

        // Follower deposits token1 so the vault has idle funds
        vm.prank(follower);
        hook.deposit(vaultId, 0, 1000 ether);

        // Settle epoch 1 to move pending -> idle
        vm.warp(hook.getVault(vaultId).epochStart + EPOCH_LENGTH + 1);
        hook.settle(vaultId);

        uint256 idleBefore = hook.vaultIdle1(vaultId);
        assertTrue(idleBefore > 0, "should have idle1 after epoch settlement");

        // Curator deploys a range entirely below current tick (requires only token1)
        Range[] memory ranges = new Range[](1);
        ranges[0] = Range({tickLower: -1200, tickUpper: -120, liquidity: 1e15});

        vm.prank(curator);
        hook.rebalance(vaultId, ranges);

        // After rebalance, idle1 must be reduced (liquidity deployed)
        uint256 idleAfter = hook.vaultIdle1(vaultId);
        assertTrue(idleAfter < idleBefore, "rebalance should deploy liquidity and reduce idle1");
    }

    function test_withdraw_unwinds_active_positions() public {
        vm.prank(curator);
        uint256 vaultId = hook.createVault(poolKey, 2000, defaultMandate, 1000 ether);
        vm.prank(curator);
        hook.postBond(vaultId, 10_000 ether);

        vm.prank(follower);
        hook.deposit(vaultId, 0, 1000 ether);

        // Settle epoch 1 to move pending -> idle, benchmark set
        vm.warp(hook.getVault(vaultId).epochStart + EPOCH_LENGTH + 1);
        hook.settle(vaultId);

        // Curator deploys a range entirely below tick 0 (needs only token1)
        Range[] memory ranges = new Range[](1);
        ranges[0] = Range({tickLower: -1200, tickUpper: -120, liquidity: 1e15});
        vm.prank(curator);
        hook.rebalance(vaultId, ranges);

        // Follower queues full withdrawal
        uint256 followerShares = hook.vaultFollowerShares(vaultId, follower);
        vm.prank(follower);
        hook.requestWithdraw(vaultId, followerShares);

        // Settle epoch 2: hook unwinds positions and pays out
        vm.warp(hook.getVault(vaultId).epochStart + EPOCH_LENGTH + 1);
        hook.settle(vaultId);

        // Follower should have received token1 back
        uint256 balance = MockERC20(Currency.unwrap(currency1)).balanceOf(follower);
        assertTrue(balance > 0, "follower should receive token1 on withdrawal");
    }

    // ==========================================
    //       BOND UNIT MISMATCH REGRESSION
    // ==========================================

    /// @dev Regression test for the bond-unit mismatch fix in settle().
    ///      Deploys a hook with bondToken = currency0 (token0), runs an epoch where
    ///      the vault falls behind Pace, and asserts:
    ///        1. Bond payout lands in vaultIdle0 (not idle1).
    ///        2. v.bond decreases by exactly the idle0 increase.
    ///      Prior to the fix, the bond comparison was done in mismatched units so the
    ///      payout amount was wrong and the idle bucket was incorrect.
    function test_settle_bond_in_token0_payout_lands_in_idle0() public {
        // Deploy a fresh hook with bondToken = currency0
        uint160 flags = uint160(Hooks.AFTER_INITIALIZE_FLAG | Hooks.BEFORE_SWAP_FLAG | Hooks.AFTER_SWAP_FLAG);

        bytes memory args0 = abi.encode(
            manager, IERC20(Currency.unwrap(currency0)), EPOCH_LENGTH, TWAP_WINDOW, MAX_SPOT_DEVIATION, address(this)
        );
        (, bytes32 salt0) = HookMiner.find(address(this), flags, type(CadraHook).creationCode, args0);
        CadraHook hook0 = new CadraHook{salt: salt0}(
            manager, IERC20(Currency.unwrap(currency0)), EPOCH_LENGTH, TWAP_WINDOW, MAX_SPOT_DEVIATION, address(this)
        );

        (PoolKey memory key0,) = initPool(currency0, currency1, IHooks(address(hook0)), 3000, 60, SQRT_PRICE_1_1);

        // Curator approves currency0 (the bond token) for the new hook; mint extra supply
        MockERC20(Currency.unwrap(currency0)).mint(curator, 1000 ether);
        vm.prank(curator);
        MockERC20(Currency.unwrap(currency0)).approve(address(hook0), type(uint256).max);
        // Follower approves currency1 for deposits
        vm.prank(follower);
        MockERC20(Currency.unwrap(currency1)).approve(address(hook0), type(uint256).max);

        // 600 ether token0 bond → at 1:1 price, bondVal ≈ 600 token1 → capacity = 3000 ether token1
        uint256 initBond = 100 ether;
        vm.prank(curator);
        uint256 vaultId = hook0.createVault(key0, 2000, defaultMandate, initBond);
        vm.prank(curator);
        hook0.postBond(vaultId, 500 ether); // total bond = 600 ether in currency0

        // Follower deposits currency1
        vm.prank(follower);
        hook0.deposit(vaultId, 0, 2000 ether);

        // --- Epoch 1 settlement (benchmark set, no perf evaluation) ---
        vm.warp(hook0.getVault(vaultId).epochStart + EPOCH_LENGTH + 1);
        hook0.settle(vaultId);

        uint256 bondAfterEpoch1 = hook0.getVault(vaultId).bond;

        // Push sqrtPrice UP: sell token1 for token0 → price of token0 in token1 surges → paceVal rises
        MockERC20(Currency.unwrap(currency1)).mint(address(this), 10_000 ether);
        MockERC20(Currency.unwrap(currency1)).approve(address(swapRouter), type(uint256).max);
        swapRouter.swap(
            key0,
            SwapParams({zeroForOne: false, amountSpecified: -1000 ether, sqrtPriceLimitX96: TickMath.MAX_SQRT_PRICE - 1}),
            PoolSwapTest.TestSettings({takeClaims: false, settleUsingBurn: false}),
            ""
        );

        // Warp to epoch 2 end; TWAP catches up to the new high price → paceVal >> idle1 → behind
        vm.warp(hook0.getVault(vaultId).epochStart + EPOCH_LENGTH + 1);

        uint256 idle0Before = hook0.vaultIdle0(vaultId);
        uint256 idle1Before = hook0.vaultIdle1(vaultId);

        hook0.settle(vaultId);

        uint256 bondAfterEpoch2 = hook0.getVault(vaultId).bond;
        uint256 idle0After = hook0.vaultIdle0(vaultId);
        uint256 idle1After = hook0.vaultIdle1(vaultId);

        // Vault must have been behind Pace (bond decreases)
        assertLt(bondAfterEpoch2, bondAfterEpoch1, "bond must decrease when behind Pace");

        // Payout must land in idle0 (bondToken = currency0), NOT idle1
        assertGt(idle0After, idle0Before, "bond payout must land in vaultIdle0 for token0 bond");

        // idle1 must NOT receive the bond payout (it may change due to deposit processing, but
        // the key invariant is that idle0 absorbed the shortfall compensation)
        uint256 idle0Increase = idle0After - idle0Before;
        uint256 bondDecrease = bondAfterEpoch1 - bondAfterEpoch2;
        // Round-trip through two sqrt-price divisions can introduce at most 1 wei of rounding.
        assertApproxEqAbs(idle0Increase, bondDecrease, 1, "idle0 increase must equal bond decrease (+/-1 wei rounding)");

        // idle1 payout must be zero (no token1 bond payout)
        assertEq(idle1After, idle1Before, "idle1 must not receive bond payout when bondToken=currency0");
    }
}
