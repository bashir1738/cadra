// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

import {Test} from "forge-std/Test.sol";
import {TwapOracle} from "../src/libraries/TwapOracle.sol";

contract TwapOracleTest is Test {
    using TwapOracle for TwapOracle.Buffer;

    TwapOracle.Buffer internal buf;

    function setUp() public {
        vm.warp(1000);
        buf.initialize(int24(-198000));
    }

    function test_window_zero_returns_current_tick() public view {
        int24 result = buf.getTwapTick(0, int24(-198100));
        assertEq(result, int24(-198100), "window=0 must return current tick");
    }

    function test_single_observation_returns_current_tick() public {
        // Only one observation — TWAP must equal current tick
        vm.warp(1300);
        int24 result = buf.getTwapTick(300, int24(-198000));
        assertEq(result, int24(-198000), "single obs TWAP == current tick");
    }

    function test_twap_averages_two_ticks() public {
        // t=1000: tick=-198000 (init)
        // t=1300: write tick=-199000
        vm.warp(1300);
        buf.write(int24(-199000));

        // window=300s: covers t=1000→t=1300
        // delta_cum at t=1300 = 0 + (-199000)*300 = -59700000
        // base at t=1000 = 0
        // TWAP = (currentCum - baseCum) / (currentTime - baseTime)
        // currentCum = -59700000
        // timeElapsed = 300
        // twapTick = -59700000/300 = -199000
        int24 twap = buf.getTwapTick(300, int24(-199000));
        assertEq(twap, int24(-199000), "TWAP over single constant period");
    }

    function test_twap_weighted_average() public {
        // t=1000: init tick=-198000
        // t=1100: write tick=-198000 (100s at -198000)
        vm.warp(1100);
        buf.write(int24(-198000));

        // t=1200: write tick=-199000 (100s at -198000)
        vm.warp(1200);
        buf.write(int24(-199000));

        // Now at t=1300 (100s at -199000), window=300s
        // cumulative from t=1000→1100: 0 + (-198000)*100 = -19800000
        // cumulative from t=1100→1200: -19800000 + (-198000)*100 = -39600000
        // current at t=1300: -39600000 + (-199000)*100 = -59500000
        // base at t=1000: tickCumulative=0
        // TWAP = (-59500000 - 0) / 300 = -198333
        int24 twap = buf.getTwapTick(300, int24(-199000));
        assertEq(twap, int24(-198333), "Weighted TWAP across 2 ticks");
    }

    function test_ring_buffer_wraps_at_256() public {
        // Write 257 observations, forcing cardinality to cap at 256 and index to wrap
        int24 tick = int24(-198000);
        for (uint16 i = 0; i < 257; i++) {
            vm.warp(1000 + (i + 1) * 10);
            buf.write(tick);
        }

        assertEq(buf.cardinality, 256, "Cardinality capped at 256");
        // index should have wrapped: 257 % 256 = 1
        assertEq(buf.index, 1, "Index wraps at 256");

        // TWAP should still work correctly after wrap
        int24 twap = buf.getTwapTick(300, tick);
        assertEq(twap, tick, "TWAP correct after ring-buffer wrap");
    }

    function test_reverts_if_not_initialized() public {
        TwapOracle.Buffer storage empty;
        assembly { empty.slot := 100 }
        vm.expectRevert(TwapOracle.BufferNotInitialized.selector);
        empty.getTwapTick(300, int24(-198000));
    }

    function test_same_block_write_is_noop() public {
        // Two writes in same block → only one observation recorded
        uint16 indexBefore = buf.index;
        buf.write(int24(-199000)); // same timestamp as init (block.timestamp == 1000)
        assertEq(buf.index, indexBefore, "Write in same block must not advance index");
        assertEq(buf.cardinality, 1, "Cardinality unchanged on same-block write");
    }
}
