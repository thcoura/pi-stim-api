// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 thcoura
// pi_clkrst_checker.sv — Generic Clock & Reset Behaviour / Activity Checker
//
// The "PI" prefix stands for "Programmable Interface".
//
// A protocol checker proves that the *handshakes on a bus* are legal, but it
// assumes the clock is running and the reset is well behaved.  This checker
// proves those assumptions: it watches a single clock + reset pair and flags
// dead clocks, glitches, wrong frequency, and malformed reset pulses.  Every
// pi_<bus>_conn instantiates one of these automatically for its bus clock; you
// can also instantiate it standalone for clocks that carry no bus (processing
// clocks, pixel clocks, gated clock branches, …).
//
// WHAT IT CHECKS
//   CLK_X          — clock goes X/Z while the block is out of reset
//   RST_X          — reset line goes X/Z at any time
//   CLK_STUCK      — clock stops toggling (no edge within MAX_IDLE_PS) while
//                    out of reset           (only when CHECK_ACTIVITY = 1)
//   CLK_SLOW       — clock period longer  than nominal ± tolerance
//   CLK_GLITCH     — clock period shorter than nominal ± tolerance (runt/glitch)
//                                            (only when CLK_PERIOD_PS  > 0)
//   RST_WIDTH      — reset asserted for less than MIN_RST_PS
//   RST_NEVER      — reset never asserted before first activity is seen
//                                            (only when EXPECT_POR    = 1)
//
// PARAMETERS
//   INSTANCE       — label printed in every failure message
//   ACTIVE_LOW     — 1: reset is active-low (RST_IN==0 means "in reset")
//   CHECK_ACTIVITY — 1: require the clock to keep toggling out of reset.
//                    Set 0 for *gated* clock branches that legally stop.
//   CLK_PERIOD_PS  — nominal clock period in ps.  0 disables frequency/glitch
//                    checking (use for clocks whose rate you do not pin down).
//   PERIOD_TOL_PCT — allowed +/- deviation from CLK_PERIOD_PS, in percent.
//   MAX_IDLE_PS    — longest gap with no clock edge tolerated when
//                    CHECK_ACTIVITY = 1 (the "clock stopped" watchdog).
//   MIN_RST_PS     — minimum legal reset-assertion pulse width in ps.
//   EXPECT_POR     — 1: require a power-on reset pulse before the clock runs.
//
// NOTE ON TIMESCALE: delays are expressed with the `1ps` time literal, so the
// compilation unit must have a timeprecision of 1ps or finer (the usual case).

`ifndef PI_CLKRST_CHECKER_SV
`define PI_CLKRST_CHECKER_SV

import pi_tb_pkg::*;

module pi_clkrst_checker #(
  parameter string INSTANCE       = "CLKRST_DEFAULT",
  parameter int    ACTIVE_LOW     = 1,
  parameter int    CHECK_ACTIVITY = 1,
  parameter int    CLK_PERIOD_PS  = 0,
  parameter int    PERIOD_TOL_PCT = 10,
  parameter int    MAX_IDLE_PS    = 1_000_000,   // 1 us
  parameter int    MIN_RST_PS     = 1_000,       // 1 ns
  parameter int    EXPECT_POR     = 0
)(
  input logic CLK,
  input logic RST_IN
);

  `define PI_CLKRST_ERR(CHK, MSG) \
    begin \
      $error("[PI CLKRST CHECKER][%0t][%s] RULE VIOLATION: %s\n%s", \
             $time, INSTANCE, CHK, MSG); \
      pi_tb_pkg::sv_err_count++; \
    end

  // "In reset" as a clean 1/0/x: 1 = asserted (held in reset), 0 = released.
  logic rst_asserted;
  always_comb begin
    if ($isunknown(RST_IN)) rst_asserted = 1'bx;
    else                    rst_asserted = (ACTIVE_LOW != 0) ? ~RST_IN : RST_IN;
  end

  // =========================================================================
  // RST_X — the reset line must never be unknown.  An X reset leaves every
  // flop in the block in an indeterminate state.
  // =========================================================================
  always @(RST_IN) begin
    if ($isunknown(RST_IN))
      `PI_CLKRST_ERR("RST_X",
        "  The reset line is X or Z.\n"
        "  Flip-flops cannot resolve whether they are being reset, so the\n"
        "  entire block powers up into an unknown state.  Action: drive the\n"
        "  reset from a known 0/1 source at time 0 (a reset generator or the\n"
        "  testbench), and make sure no tri-state path feeds it.")
  end

  // =========================================================================
  // CLK_X — the clock must never be unknown while the block is out of reset.
  // (During reset an undriven/parked clock is tolerated.)
  // =========================================================================
  always @(CLK) begin
    if ($isunknown(CLK) && rst_asserted === 1'b0)
      `PI_CLKRST_ERR("CLK_X",
        "  The clock is X or Z while the block is out of reset.\n"
        "  An unknown clock edge samples every synchronous element into X.\n"
        "  Action: ensure the clock source (PLL / oscillator / clock gate) is\n"
        "  enabled and driving a clean 0/1 before reset is released.")
  end

  // =========================================================================
  // CLK_STUCK — activity watchdog.  While out of reset the clock must produce
  // an edge at least every MAX_IDLE_PS.  Disabled for gated clock branches.
  // =========================================================================
  realtime t_last_edge;
  initial  t_last_edge = 0;
  always @(CLK) t_last_edge = $realtime;

  generate if (CHECK_ACTIVITY != 0) begin : g_activity
    initial begin
      forever begin
        #(MAX_IDLE_PS * 1ps);
        if (rst_asserted === 1'b0 &&
            ($realtime - t_last_edge) >= (MAX_IDLE_PS * 1ps))
          `PI_CLKRST_ERR("CLK_STUCK",
            "  The clock stopped toggling while the block is out of reset.\n"
            "  No edge was seen within the MAX_IDLE_PS watchdog window, so any\n"
            "  in-flight bus transaction or state machine is frozen.  Action:\n"
            "  check the clock gate enable, PLL lock, or clock-mux select that\n"
            "  feeds this clock.  If this clock is *meant* to be gated off,\n"
            "  instantiate this checker with CHECK_ACTIVITY = 0.")
      end
    end
  end endgenerate

  // =========================================================================
  // CLK_SLOW / CLK_GLITCH — frequency and glitch policing.  Each posedge-to-
  // posedge interval out of reset must fall within CLK_PERIOD_PS ± tolerance.
  // =========================================================================
  generate if (CLK_PERIOD_PS > 0) begin : g_period
    realtime t_prev_pos;
    initial  t_prev_pos = -1;
    always @(posedge CLK) begin
      if (rst_asserted === 1'b0 && t_prev_pos >= 0) begin
        realtime per;
        per = $realtime - t_prev_pos;
        if (per > ((CLK_PERIOD_PS * (100 + PERIOD_TOL_PCT)) / 100) * 1ps)
          `PI_CLKRST_ERR("CLK_SLOW",
            "  The clock period is longer than the nominal period + tolerance.\n"
            "  Either the frequency dropped or a posedge was dropped entirely.\n"
            "  Action: verify the PLL/divider setting and that no clock gate is\n"
            "  half-closing the clock.  Adjust CLK_PERIOD_PS / PERIOD_TOL_PCT\n"
            "  if this rate is expected.")
        else if (per < ((CLK_PERIOD_PS * (100 - PERIOD_TOL_PCT)) / 100) * 1ps)
          `PI_CLKRST_ERR("CLK_GLITCH",
            "  The clock period is shorter than the nominal period - tolerance.\n"
            "  A runt pulse / glitch produced two posedges too close together,\n"
            "  which can double-clock flops and corrupt state.  Action: inspect\n"
            "  the clock-mux / clock-gate for glitchy switching and ensure\n"
            "  glitch-free clock-gating cells are used.")
      end
      t_prev_pos = $realtime;
    end
  end endgenerate

  // =========================================================================
  // RST_WIDTH — when reset asserts it must stay asserted at least MIN_RST_PS,
  // otherwise downstream flops may not all see it.
  // =========================================================================
  realtime t_rst_assert;
  initial  t_rst_assert = -1;
  always @(rst_asserted) begin
    if (rst_asserted === 1'b1) begin
      t_rst_assert = $realtime;
    end
    else if (rst_asserted === 1'b0 && t_rst_assert >= 0) begin
      if (($realtime - t_rst_assert) < (MIN_RST_PS * 1ps))
        `PI_CLKRST_ERR("RST_WIDTH",
          "  The reset pulse is narrower than MIN_RST_PS.\n"
          "  A reset that deasserts too quickly may not propagate to every\n"
          "  flop in the block, leaving part of the design un-reset.  Action:\n"
          "  hold reset for the documented minimum number of cycles before\n"
          "  releasing it (the synchronous-deassert window).")
    end
  end

  // =========================================================================
  // RST_NEVER — optional power-on-reset requirement: a reset pulse must occur
  // before the clock starts producing edges.
  // =========================================================================
  generate if (EXPECT_POR != 0) begin : g_por
    bit por_seen;
    bit por_reported;
    initial begin por_seen = 1'b0; por_reported = 1'b0; end
    always @(rst_asserted) if (rst_asserted === 1'b1) por_seen = 1'b1;
    always @(posedge CLK) begin
      if (!por_seen && !por_reported) begin
        por_reported = 1'b1;   // report once, not on every edge
        `PI_CLKRST_ERR("RST_NEVER",
          "  The clock began toggling but no power-on reset was ever asserted.\n"
          "  The block was never initialised, so its registers hold X.  Action:\n"
          "  assert reset at time 0 and hold it across the first clock edges.")
      end
    end
  end endgenerate

  `undef PI_CLKRST_ERR

endmodule : pi_clkrst_checker

`endif // PI_CLKRST_CHECKER_SV
