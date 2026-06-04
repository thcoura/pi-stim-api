// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 thcoura
// pi_apb_checker.sv — APB Protocol Checker
//
// Original SystemVerilog assertions for the APB protocol.
// APB is a simple, low-bandwidth peripheral bus with a two-phase
// (SETUP + ACCESS) transfer handshake.
//
// Parameters:
//   BUS_INSTANCE  — label printed in every assertion-failure message
//   VERIFY_MASTER — 1: check master (bridge) outputs
//   VERIFY_SLAVE  — 1: check slave outputs
//   PSEL_N        — number of slave-select lines
//   ADDR_WDTH     — address bus width in bits
//   DATA_WDTH     — data bus width in bits
//   CONFIG_XPROP  — 1: check for X/Z on control signals
//   CONFIG_RCMND  — 1: enforce recommended practices

`ifndef PI_APB_CHECKER_SV
`define PI_APB_CHECKER_SV

import pi_tb_pkg::*;

module pi_apb_checker #(
  parameter string BUS_INSTANCE  = "APB_DEFAULT",
  parameter int    VERIFY_MASTER = 1,
  parameter int    VERIFY_SLAVE  = 1,
  parameter int    PSEL_N        = 4,
  parameter int    ADDR_WDTH     = 32,
  parameter int    DATA_WDTH     = 32,
  parameter int    CONFIG_XPROP  = 1,
  parameter int    CONFIG_RCMND  = 1
)(
  input logic                   PCLK,
  input logic                   PRESETn,
  input logic [PSEL_N-1:0]      PSEL,     // One-hot or binary slave select
  input logic                   PENABLE,  // Transfer enable (ACCESS phase)
  input logic                   PREADY,   // Slave ready
  input logic [ADDR_WDTH-1:0]   PADDR,    // Address
  input logic                   PWRITE,   // 1=write, 0=read
  input logic [DATA_WDTH-1:0]   PWDATA,   // Write data
  input logic [DATA_WDTH-1:0]   PRDATA,   // Read data
  input logic                   PSLVERR   // Slave error
);

  `define PI_APB_ERR(CHK, MSG) \
    begin \
      $error("[PI APB CHECKER][%0t][%s] RULE VIOLATION: %s\n%s", \
             $time, BUS_INSTANCE, CHK, MSG); \
      pi_tb_pkg::sv_err_count++; \
    end

  // =========================================================================
  // X-PROPAGATION CHECKS
  // =========================================================================
  generate if (CONFIG_XPROP) begin : g_xprop

    property p_psel_no_x;
      @(posedge PCLK) disable iff (!PRESETn)
      !$isunknown(PSEL);
    endproperty
    a_psel_no_x: assert property (p_psel_no_x) else
      `PI_APB_ERR("PSEL_X",
        "  PSEL contains X or Z.\n"
        "  PSEL is used by each slave to know whether it is selected for a\n"
        "  transfer.  An X/Z PSEL means a slave cannot determine if it is\n"
        "  being addressed, which leads to it either ignoring valid accesses\n"
        "  or responding when it should not.\n"
        "  Cause: The APB bridge's slave-select logic (address decoder) has\n"
        "  an undriven or X-propagating path.  Action: Trace the PSEL driver\n"
        "  and ensure the decoder has complete coverage of the address space.");

    property p_penable_no_x;
      @(posedge PCLK) disable iff (!PRESETn)
      !$isunknown(PENABLE);
    endproperty
    a_penable_no_x: assert property (p_penable_no_x) else
      `PI_APB_ERR("PENABLE_X",
        "  PENABLE contains X or Z.\n"
        "  PENABLE marks the ACCESS phase of the APB transfer.  An unknown\n"
        "  PENABLE means the slave cannot distinguish the SETUP phase from\n"
        "  the ACCESS phase.  This will either cause the slave to register\n"
        "  the transfer in the wrong phase or suppress the access entirely.\n"
        "  Action: Ensure PENABLE is driven from a reset register in the bridge.");

    property p_pwrite_no_x;
      @(posedge PCLK) disable iff (!PRESETn)
      (|PSEL) |-> !$isunknown(PWRITE);
    endproperty
    a_pwrite_no_x: assert property (p_pwrite_no_x) else
      `PI_APB_ERR("PWRITE_X",
        "  PWRITE contains X or Z during an active PSEL.\n"
        "  When a slave is selected (PSEL=1), PWRITE tells it whether the\n"
        "  access is a read or write.  X/Z on PWRITE means the slave may\n"
        "  write PRDATA into its registers during a read, or read from\n"
        "  PWDATA during a write, corrupting data in both cases.\n"
        "  Action: Drive PWRITE from a properly reset flip-flop.");

    property p_pready_no_x;
      @(posedge PCLK) disable iff (!PRESETn)
      (|PSEL && PENABLE) |-> !$isunknown(PREADY);
    endproperty
    a_pready_no_x: assert property (p_pready_no_x) else
      `PI_APB_ERR("PREADY_X",
        "  PREADY contains X or Z during an active transfer (PSEL=1, PENABLE=1).\n"
        "  PREADY signals to the bridge that the slave has completed the\n"
        "  transfer.  An unknown PREADY means the bridge cannot determine\n"
        "  when to sample PRDATA or deassert PENABLE, stalling the bus\n"
        "  indefinitely or prematurely ending the transfer.\n"
        "  Action: Ensure PREADY is driven to 1 by default and only\n"
        "  deasserted when the slave genuinely needs wait states.");

    property p_pslverr_no_x;
      @(posedge PCLK) disable iff (!PRESETn)
      (|PSEL && PENABLE && PREADY) |-> !$isunknown(PSLVERR);
    endproperty
    a_pslverr_no_x: assert property (p_pslverr_no_x) else
      `PI_APB_ERR("PSLVERR_X",
        "  PSLVERR contains X or Z at transfer completion (PSEL=PENABLE=PREADY=1).\n"
        "  PSLVERR must be a valid 0 or 1 at transfer completion.  X/Z on\n"
        "  PSLVERR prevents the bridge from deciding whether the transfer\n"
        "  succeeded or failed, which propagates to HRESP on the AHB side\n"
        "  and to the C API error tracking.\n"
        "  Action: Drive PSLVERR=0 by default in the slave and only assert\n"
        "  it to 1 when a genuine access error is detected.");

    property p_paddr_no_x;
      @(posedge PCLK) disable iff (!PRESETn)
      (|PSEL) |-> !$isunknown(PADDR);
    endproperty
    a_paddr_no_x: assert property (p_paddr_no_x) else
      `PI_APB_ERR("PADDR_X",
        "  PADDR contains X or Z while PSEL is asserted.\n"
        "  The slave uses PADDR to select the target register.  X/Z on PADDR\n"
        "  means the slave cannot resolve which register is being accessed, and\n"
        "  the PRDATA mux will produce X, and a write will go to an undefined\n"
        "  register.  Both cases cause silent data corruption.\n"
        "  Action: Ensure the APB bridge drives PADDR from a valid, reset register\n"
        "  before asserting PSEL.");

    property p_pwdata_no_x_write;
      @(posedge PCLK) disable iff (!PRESETn)
      (|PSEL && PENABLE && PWRITE) |-> !$isunknown(PWDATA);
    endproperty
    a_pwdata_no_x_write: assert property (p_pwdata_no_x_write) else
      `PI_APB_ERR("PWDATA_X",
        "  PWDATA contains X or Z during a write ACCESS phase (PSEL=PENABLE=1, PWRITE=1).\n"
        "  The slave latches PWDATA at the point where PSEL=PENABLE=PREADY=1.\n"
        "  X/Z on PWDATA means the slave will store an undefined value into the\n"
        "  target register.  Any subsequent read of that register will return an\n"
        "  X-derived value that the C BFM will collapse to 0 or 1, causing\n"
        "  silent and undetectable data corruption in the C stimulus.\n"
        "  Action: Drive PWDATA from a known value before asserting PSEL.");

  end endgenerate

  // =========================================================================
  // MASTER/BRIDGE OUTPUT RULES  (VERIFY_MASTER=1)
  // =========================================================================
  generate if (VERIFY_MASTER) begin : g_master

    // -----------------------------------------------------------------------
    // PSEL must be deasserted during reset
    // -----------------------------------------------------------------------
    property p_psel_reset;
      @(posedge PCLK)
      !PRESETn |-> (PSEL == '0);
    endproperty
    a_psel_reset: assert property (p_psel_reset) else
      `PI_APB_ERR("PSEL_ACTIVE_DURING_RESET",
        "  PSEL is asserted while PRESETn=0.\n"
        "  The APB bridge must deassert all PSEL signals during reset to\n"
        "  prevent slaves from receiving spurious setup pulses while their\n"
        "  internal state machines are in an undefined state.\n"
        "  Action: Gate all PSEL outputs through the PRESETn reset signal.");

    // -----------------------------------------------------------------------
    // PENABLE must be deasserted during reset
    // -----------------------------------------------------------------------
    property p_penable_reset;
      @(posedge PCLK)
      !PRESETn |-> !PENABLE;
    endproperty
    a_penable_reset: assert property (p_penable_reset) else
      `PI_APB_ERR("PENABLE_ACTIVE_DURING_RESET",
        "  PENABLE is asserted while PRESETn=0.\n"
        "  Like PSEL, PENABLE must be deasserted during reset.  If PENABLE\n"
        "  is asserted during reset, a slave may interpret it as a valid\n"
        "  ACCESS phase and latch undefined PADDR/PWDATA values into its\n"
        "  registers.  Action: Reset PENABLE to 0 along with PSEL.");

    // -----------------------------------------------------------------------
    // PENABLE must be deasserted in the SETUP phase (PSEL=1, PENABLE=0)
    // and asserted in the ACCESS phase (PSEL=1, PENABLE=1)
    // -----------------------------------------------------------------------
    property p_setup_then_access;
      @(posedge PCLK) disable iff (!PRESETn)
      ($rose(|PSEL)) |=> PENABLE;
    endproperty
    a_setup_then_access: assert property (p_setup_then_access) else
      `PI_APB_ERR("PENABLE_NOT_ASSERTED_AFTER_SETUP",
        "  PSEL was asserted (SETUP phase) but PENABLE was NOT asserted in\n"
        "  the immediately following clock cycle (ACCESS phase).\n"
        "  The APB protocol requires exactly one SETUP cycle (PSEL=1,\n"
        "  PENABLE=0) followed immediately by the ACCESS cycle (PSEL=1,\n"
        "  PENABLE=1).  Omitting or delaying PENABLE means the transfer\n"
        "  never completes from the slave's perspective.\n"
        "  Cause: The APB bridge has extra latency in its PENABLE assertion\n"
        "  logic, or PENABLE is gated by a condition that is not met.\n"
        "  Action: Ensure the bridge asserts PENABLE one cycle after PSEL.");

    // -----------------------------------------------------------------------
    // PADDR, PWRITE, PWDATA must be stable from SETUP through ACCESS
    // -----------------------------------------------------------------------
    // Unbounded (##[0:$]) eventuality — expensive in simulation, so it lives
    // behind the PI_ENABLE_LIVENESS activation fence (see §19.1 / pi_tb_pkg).
    // The bounded p_paddr_stable_access below covers the common ACCESS-phase
    // case at no liveness cost.
`ifdef PI_ENABLE_LIVENESS
    property p_paddr_stable;
      @(posedge PCLK) disable iff (!PRESETn)
      (|PSEL && !PENABLE) |=> ##[0:$] (PENABLE && (PADDR == $past(PADDR)));
    endproperty
    a_paddr_stable: assert property (p_paddr_stable) else
      `PI_APB_ERR("PADDR_NOT_STABLE_TO_ACCESS",
        "  PADDR changed between the SETUP phase and the ACCESS phase.\n"
        "  PADDR sampled when PSEL first asserts must still hold when PENABLE\n"
        "  rises.  Action: latch PADDR in the bridge before asserting PSEL.");
`endif

    property p_paddr_stable_access;
      @(posedge PCLK) disable iff (!PRESETn)
      (|PSEL && PENABLE && !PREADY) |-> $stable(PADDR);
    endproperty
    a_paddr_stable_access: assert property (p_paddr_stable_access) else
      `PI_APB_ERR("PADDR_CHANGED_IN_ACCESS",
        "  PADDR changed during the ACCESS phase (PSEL=PENABLE=1, PREADY=0).\n"
        "  PADDR must remain stable for the entire duration of the transfer,\n"
        "  from the rising edge of PSEL in the SETUP cycle through to the\n"
        "  rising edge at which PREADY is sampled.\n"
        "  A changing PADDR mid-transfer means the slave will complete the\n"
        "  access to a different address than intended, silently corrupting\n"
        "  the target register.\n"
        "  Action: Ensure the APB bridge latches PADDR before asserting\n"
        "  PSEL and holds it until after PREADY is received.");

    property p_pwrite_stable_access;
      @(posedge PCLK) disable iff (!PRESETn)
      (|PSEL && PENABLE && !PREADY) |-> $stable(PWRITE);
    endproperty
    a_pwrite_stable_access: assert property (p_pwrite_stable_access) else
      `PI_APB_ERR("PWRITE_CHANGED_IN_ACCESS",
        "  PWRITE changed during the ACCESS phase while PREADY=0.\n"
        "  PWRITE must be stable for the entire transfer duration.\n"
        "  If PWRITE changes during the ACCESS phase, the slave may switch\n"
        "  from write to read (or vice-versa) mid-transfer, resulting in\n"
        "  either a lost write or an unintended read-modify-write.\n"
        "  Action: Hold PWRITE stable from SETUP through end of ACCESS.");

    property p_pwdata_stable_access;
      @(posedge PCLK) disable iff (!PRESETn)
      (|PSEL && PENABLE && PWRITE && !PREADY) |-> $stable(PWDATA);
    endproperty
    a_pwdata_stable_access: assert property (p_pwdata_stable_access) else
      `PI_APB_ERR("PWDATA_CHANGED_IN_ACCESS",
        "  PWDATA changed during a write ACCESS phase while PREADY=0.\n"
        "  PWDATA must remain stable from the SETUP phase through to the\n"
        "  completion of the ACCESS phase (PREADY=1) for write transfers.\n"
        "  If PWDATA changes mid-transfer, the slave will latch an incorrect\n"
        "  value into the target register.\n"
        "  Action: Latch the write data before asserting PSEL and hold it.");

    // -----------------------------------------------------------------------
    // PENABLE must deassert after transfer completes
    // -----------------------------------------------------------------------
    property p_penable_clears_after_xfer;
      @(posedge PCLK) disable iff (!PRESETn)
      (|PSEL && PENABLE && PREADY) |=>
        (!PENABLE || (|PSEL && !PENABLE));  // PENABLE=0, or back to SETUP
    endproperty
    a_penable_clears_after_xfer: assert property (p_penable_clears_after_xfer) else
      `PI_APB_ERR("PENABLE_STAYS_HIGH",
        "  PENABLE remained asserted after transfer completion (PREADY=1).\n"
        "  At the end of an ACCESS phase (PSEL=PENABLE=PREADY=1), the bridge\n"
        "  must deassert PENABLE on the next cycle (either back to SETUP for\n"
        "  the next transfer, or IDLE with PSEL=PENABLE=0).\n"
        "  A stuck-high PENABLE causes the slave to interpret the next cycle\n"
        "  as an additional ACCESS phase with stale PADDR/PWDATA, potentially\n"
        "  registering a duplicate write into the slave registers.\n"
        "  Action: Fix the bridge state machine to clear PENABLE after PREADY.");

  end endgenerate

  // =========================================================================
  // SLAVE OUTPUT RULES  (VERIFY_SLAVE=1)
  // =========================================================================
  generate if (VERIFY_SLAVE) begin : g_slave

    // -----------------------------------------------------------------------
    // PSLVERR must be 0 when not in transfer completion
    // -----------------------------------------------------------------------
    property p_pslverr_only_at_completion;
      @(posedge PCLK) disable iff (!PRESETn)
      (!(|PSEL && PENABLE && PREADY)) |-> !PSLVERR;
    endproperty
    a_pslverr_only_at_completion: assert property (p_pslverr_only_at_completion) else
      `PI_APB_ERR("PSLVERR_OUTSIDE_COMPLETION",
        "  PSLVERR is asserted when the transfer is NOT at completion\n"
        "  (i.e., PSEL=1, PENABLE=1, and PREADY=1 are not all true together).\n"
        "  PSLVERR is only meaningful at transfer completion.  Asserting it\n"
        "  at any other point (e.g., in the SETUP phase or while PREADY=0)\n"
        "  is meaningless and may confuse the bridge into signalling an error\n"
        "  for a transfer that has not yet been sampled.\n"
        "  Action: Gate PSLVERR with (PSEL & PENABLE & PREADY) in the slave.");

    // -----------------------------------------------------------------------
    // PRDATA must be valid at transfer completion for reads
    // -----------------------------------------------------------------------
    generate if (CONFIG_XPROP) begin : g_prdata_x
      property p_prdata_valid_at_completion;
        @(posedge PCLK) disable iff (!PRESETn)
        (|PSEL && PENABLE && PREADY && !PWRITE) |->
          !$isunknown(PRDATA);
      endproperty
      a_prdata_valid_at_completion: assert property (p_prdata_valid_at_completion) else
        `PI_APB_ERR("PRDATA_X_AT_COMPLETION",
          "  PRDATA contains X or Z at transfer completion for a READ transfer\n"
          "  (PSEL=PENABLE=PREADY=1, PWRITE=0).\n"
          "  The APB bridge samples PRDATA exactly at the rising edge where\n"
          "  PREADY goes high.  An X or Z on PRDATA at this point means the\n"
          "  bridge will capture undefined data, which will be forwarded to\n"
          "  the CPU as the register value.  This will cause incorrect\n"
          "  behaviour in any C stimulus that reads this register.\n"
          "  Action: Ensure the slave drives a valid PRDATA value before\n"
          "  asserting PREADY.  Specifically check whether the slave's\n"
          "  PRDATA mux has a default/else clause that covers all addresses.");
    end endgenerate

    end endgenerate

    // -----------------------------------------------------------------------
    // PSEL must be one-hot when PSEL_N > 1.  Multiple slaves selected
    // simultaneously causes bus contention on PRDATA/PREADY/PSLVERR.
    // -----------------------------------------------------------------------
    generate if (PSEL_N > 1) begin : g_psel_onehot
      property p_psel_onehot;
        @(posedge PCLK) disable iff (!PRESETn)
        $onehot0(PSEL);
      endproperty
      a_psel_onehot: assert property (p_psel_onehot) else
        `PI_APB_ERR("PSEL_NOT_ONEHOT",
          "  PSEL has more than one bit set simultaneously.\n"
          "  The APB address decoder must assert exactly one PSEL bit at a\n"
          "  time (or none, when idle).  Multiple simultaneous PSEL assertions\n"
          "  mean multiple slaves are selected, causing them all to drive\n"
          "  PRDATA, PREADY, and PSLVERR concurrently — bus contention.\n"
          "  Action: Fix the address decoder for one-hot mutual exclusion.");

    end endgenerate

    // -----------------------------------------------------------------------
    // PSEL must not glitch — stable during the ACCESS phase.
    // -----------------------------------------------------------------------
    property p_psel_stable_in_access;
      @(posedge PCLK) disable iff (!PRESETn)
      (|PSEL && PENABLE && !PREADY) |-> $stable(PSEL);
    endproperty
    a_psel_stable_in_access: assert property (p_psel_stable_in_access) else
      `PI_APB_ERR("PSEL_CHANGED_DURING_ACCESS",
        "  PSEL changed during the ACCESS phase while PREADY=0.\n"
        "  PSEL must remain stable until the transfer completes (PREADY=1).\n"
        "  A glitch on PSEL mid-transfer deselects the slave before it\n"
        "  finishes, causing an incomplete register access.\n"
        "  Action: Ensure PSEL is registered and stable; check the address\n"
        "  decoder for combinational glitches.");

    // -----------------------------------------------------------------------
    // PREADY deadlock detection — stuck at 0 while slave is selected.
    // -----------------------------------------------------------------------
    property p_pready_timeout;
      @(posedge PCLK) disable iff (!PRESETn)
      (|PSEL && PENABLE) |-> (wait_ctr < 128);
    endproperty
    a_pready_timeout: assert property (p_pready_timeout) else
      `PI_APB_ERR("PREADY_STUCK_LOW",
        "  PREADY has remained low for more than 128 consecutive cycles\n"
        "  while the transfer is active (PSEL=1, PENABLE=1).\n"
        "  The slave is permanently stalled: selected but never completing.\n"
        "  Causes: (a) Slave state machine hung. (b) Clock domain not toggling.\n"
        "  (c) Slave waiting for external handshake that never completes.\n"
        "  Action: Investigate the slave's PREADY generation logic and\n"
        "  verify clock and reset are active.");

    // -----------------------------------------------------------------------
    // PENABLE must be 0 when no slave is selected (IDLE state).
    // -----------------------------------------------------------------------
    property p_idle_psel_penable;
      @(posedge PCLK) disable iff (!PRESETn)
      (!(|PSEL)) |-> !PENABLE;
    endproperty
    a_idle_psel_penable: assert property (p_idle_psel_penable) else
      `PI_APB_ERR("PENABLE_HIGH_WHEN_PSEL_LOW",
        "  PENABLE is asserted while all PSEL bits are deasserted.\n"
        "  PENABLE must be 0 when no slave is selected (IDLE state).\n"
        "  An asserted PENABLE without PSEL means the bridge is in an\n"
        "  illegal state; slave behavior is undefined.\n"
        "  Action: Fix the APB bridge state machine to deassert PENABLE\n"
        "  whenever PSEL=0.");

    // -----------------------------------------------------------------------
    // PSEL and PENABLE must not be asserted on the same clock edge
    // (i.e. the SETUP phase must not be skipped).
    // -----------------------------------------------------------------------
    property p_no_psel_penable_simultaneous;
      @(posedge PCLK) disable iff (!PRESETn)
      ($rose(|PSEL)) |-> !PENABLE;
    endproperty
    a_no_psel_penable_simultaneous: assert property (p_no_psel_penable_simultaneous) else
      `PI_APB_ERR("PSEL_PENABLE_SIMULTANEOUS",
        "  PSEL and PENABLE were asserted on the same clock edge.\n"
        "  The APB protocol requires one SETUP cycle (PSEL=1, PENABLE=0)\n"
        "  before the ACCESS cycle.  Skipping SETUP means the slave has\n"
        "  no time to sample PADDR/PWRITE before ACCESS, causing it to\n"
        "  access the wrong register or direction.\n"
        "  Action: Fix the bridge state machine to assert PSEL one cycle\n"
        "  before PENABLE.");

    // -----------------------------------------------------------------------
    // At transfer end: PSEL must deassert or PENABLE must deassert.
    // Both cannot remain high past PREADY=1.
    // -----------------------------------------------------------------------
    property p_psel_deassert_after_xfer;
      @(posedge PCLK) disable iff (!PRESETn)
      (|PSEL && PENABLE && PREADY) |=>
        (!(|PSEL) || !PENABLE);
    endproperty
    a_psel_deassert_after_xfer: assert property (p_psel_deassert_after_xfer) else
      `PI_APB_ERR("PSEL_HELD_AFTER_XFER",
        "  PSEL and PENABLE both remained asserted after transfer completion\n"
        "  (PREADY=1).  At the end of the ACCESS phase, the bridge must either\n"
        "  deassert PSEL (back to IDLE) or deassert PENABLE (back to SETUP).\n"
        "  Holding both past completion causes the slave to interpret this as\n"
        "  a new ACCESS phase with stale signals.\n"
        "  Action: Ensure PSEL and/or PENABLE clear after PREADY=1.");

  end endgenerate

  // -------------------------------------------------------------------------
  // Wait-state counter for PREADY timeout check
  // -------------------------------------------------------------------------
  int unsigned wait_ctr;

  always_ff @(posedge PCLK or negedge PRESETn) begin
    if (!PRESETn) wait_ctr <= 0;
    else if (|PSEL && PENABLE && !PREADY) wait_ctr <= wait_ctr + 1;
    else                                   wait_ctr <= 0;
  end

  `undef PI_APB_ERR

endmodule : pi_apb_checker

`endif // PI_APB_CHECKER_SV
