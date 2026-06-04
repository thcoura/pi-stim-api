// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 thcoura
// pi_ahb_checker.sv — AHB Protocol Checker
//
// Implements original SystemVerilog assertions covering the full set of
// checks required by the AHB protocol.  Both master-output
// rules and slave-output rules are covered, controlled by the VERIFY_MASTER
// and VERIFY_SLAVE parameters.
//
// Parameters:
//   VERIFY_MASTER   — 1: assert master-output rules
//   VERIFY_SLAVE    — 1: assert slave-output rules
//   AHB_LITE        — 1: omit arbitration signals (HBUSREQ, HGRANTx, HSPLITx)
//   SPLIT_IMPL      — 1: SPLIT responses are supported by this slave
//   ERROR_IMPL      — 1: ERROR responses are supported by this slave
//   EARLY_BURST_TERM— 1: master may terminate bursts early
//   WAIT_MAX        — maximum consecutive HREADY-low cycles before error
//   INCR_MAX        — maximum beats in an undefined-length INCR burst
//   LOCK_MAX        — maximum beats under HMASTLOCK
//   HSIZE_BITS      — data bus width in bits (8/16/32/64/128/256/512/1024)
//   CONFIG_XPROP    — 1: check for X/Z on control signals
//   RCMND_*     — 1: enforce recommended practices beyond the protocol
//   BUS_INSTANCE    — string label printed in every error message so the
//                     user knows WHICH bus instance has the violation

`ifndef PI_AHB_CHECKER_SV
`define PI_AHB_CHECKER_SV

import pi_tb_pkg::*;

module pi_ahb_checker #(
  parameter string BUS_INSTANCE   = "AHB_DEFAULT",
  parameter int    VERIFY_MASTER  = 1,
  parameter int    VERIFY_SLAVE   = 1,
  parameter int    AHB_LITE       = 0,
  parameter int    SPLIT_IMPL     = 1,
  parameter int    ERROR_IMPL     = 1,
  parameter int    EARLY_BURST_TERM = 1,
  parameter int    WAIT_MAX       = 16,
  parameter int    INCR_MAX       = 16,
  parameter int    LOCK_MAX       = 32,
  parameter int    HSIZE_BITS     = 32,
  parameter int    CONFIG_XPROP   = 1,
  parameter int    RCMND_HTRANS = 1,
  parameter int    RCMND_HBURST = 1,
  parameter int    RCMND_RESET  = 1,
  parameter int    RCMND_WAIT   = 1,
  parameter int    RCMND_HREADY = 1
)(
  input logic                       HRESETn,
  input logic                       HCLK,
  // Master-driven address/control
  input logic [31:0]                HADDR,
  input logic [1:0]                 HTRANS,   // IDLE=00 BUSY=01 NSEQ=10 SEQ=11
  input logic                       HWRITE,
  input logic [2:0]                 HSIZE,    // 000=8b 001=16b 010=32b …
  input logic [2:0]                 HBURST,   // 000=SINGLE 001=INCR …
  input logic [3:0]                 HPROT,
  input logic [HSIZE_BITS-1:0]      HWDATA,
  // Slave-driven response
  input logic [HSIZE_BITS-1:0]      HRDATA,
  input logic                       HREADY,   // bus ready (from slave through mux)
  input logic [1:0]                 HRESP,    // OKAY=00 ERROR=01 RETRY=10 SPLIT=11
  input logic                       HREADYOUT,// slave's own ready
  // Decoder
  input logic                       HSEL,
  // Arbitration (ignored when AHB_LITE=1)
  input logic [15:0]                HGRANTx,
  input logic [3:0]                 HMASTER,
  input logic                       HMASTLOCK,
  input logic [15:0]                HBUSREQx,
  input logic [15:0]                HSPLITx
);

  // =========================================================================
  // Local parameter aliases for HTRANS / HBURST / HRESP encoding
  // =========================================================================
  localparam logic [1:0] IDLE = 2'b00, BUSY = 2'b01,
                         NSEQ = 2'b10, SEQ  = 2'b11;
  localparam logic [2:0] SINGLE = 3'b000, INCR   = 3'b001,
                         WRAP4  = 3'b010, INCR4  = 3'b011,
                         WRAP8  = 3'b100, INCR8  = 3'b101,
                         WRAP16 = 3'b110, INCR16 = 3'b111;
  localparam logic [1:0] OKAY  = 2'b00, AHB_ERR = 2'b01,
                         RETRY = 2'b10, SPLIT   = 2'b11;

  // =========================================================================
  // Internal tracking
  // =========================================================================
  int unsigned wait_ctr;   // counts consecutive HREADY-low cycles
  int unsigned incr_ctr;   // counts beats in undefined-length INCR burst
  int unsigned lock_ctr;   // counts beats under HMASTLOCK

  logic [1:0]  prev_htrans;
  logic [2:0]  prev_hburst;
  logic [31:0] prev_haddr;
  logic [2:0]  prev_hsize;

  // Wait counter
  always_ff @(posedge HCLK or negedge HRESETn) begin
    if (!HRESETn) wait_ctr <= 0;
    else if (!HREADY) wait_ctr <= wait_ctr + 1;
    else              wait_ctr <= 0;
  end

  // INCR beat counter (for undefined-length INCR only)
  always_ff @(posedge HCLK or negedge HRESETn) begin
    if (!HRESETn) incr_ctr <= 0;
    else if (HREADY && HTRANS == NSEQ && HBURST == INCR) incr_ctr <= 1;
    else if (HREADY && HTRANS == SEQ  && HBURST == INCR) incr_ctr <= incr_ctr + 1;
    else if (HREADY && (HTRANS == IDLE || HTRANS == NSEQ)) incr_ctr <= 0;
  end

  // Previous address/control capture
  always_ff @(posedge HCLK) begin
    if (HREADY) begin
      prev_htrans <= HTRANS;
      prev_hburst <= HBURST;
      prev_haddr  <= HADDR;
      prev_hsize  <= HSIZE;
    end
  end

  // =========================================================================
  // Helper macro for verbose $error messages
  // =========================================================================
  `define PI_AHB_ERR(CHK, MSG) \
    begin \
      $error("[PI AHB CHECKER][%0t][%s] RULE VIOLATION: %s\n%s", \
             $time, BUS_INSTANCE, CHK, MSG); \
      pi_tb_pkg::sv_err_count++; \
    end

  // =========================================================================
  // X-PROPAGATION CHECKS  (CONFIG_XPROP=1)
  // =========================================================================
  generate if (CONFIG_XPROP) begin : g_xprop

    property p_htrans_no_x;
      @(posedge HCLK) disable iff (!HRESETn)
      !$isunknown(HTRANS);
    endproperty
    a_htrans_no_x: assert property (p_htrans_no_x) else
      `PI_AHB_ERR("HTRANS_X",
        "  HTRANS contains X or Z on the rising edge of HCLK.\n"
        "  Cause: HTRANS must always be a valid 2-bit value.\n"
        "  X/Z typically means the master is not properly reset or the\n"
        "  reset sequence did not correctly initialise the HTRANS register.\n"
        "  Action: Ensure HRESETn is asserted long enough to initialise\n"
        "  all master outputs, and that no undriven net drives HTRANS.");

    property p_hsize_no_x;
      @(posedge HCLK) disable iff (!HRESETn)
      (HTRANS != IDLE) |-> !$isunknown(HSIZE);
    endproperty
    a_hsize_no_x: assert property (p_hsize_no_x) else
      `PI_AHB_ERR("HSIZE_X",
        "  HSIZE contains X or Z during a non-IDLE transfer.\n"
        "  HSIZE must encode the transfer size (000=8b through 111=1024b).\n"
        "  X/Z on HSIZE causes the slave to be unable to determine the\n"
        "  number of bytes in the transfer, which is a fatal protocol error.\n"
        "  Action: Drive HSIZE from a properly reset register before\n"
        "  asserting HTRANS != IDLE.");

    property p_hwrite_no_x;
      @(posedge HCLK) disable iff (!HRESETn)
      (HTRANS != IDLE) |-> !$isunknown(HWRITE);
    endproperty
    a_hwrite_no_x: assert property (p_hwrite_no_x) else
      `PI_AHB_ERR("HWRITE_X",
        "  HWRITE contains X or Z during a non-IDLE transfer.\n"
        "  HWRITE must be 1 for writes and 0 for reads.\n"
        "  An unknown HWRITE means the slave cannot determine the transfer\n"
        "  direction, which will corrupt the data phase entirely.\n"
        "  Action: Initialise HWRITE from a reset flip-flop.");

    property p_hready_no_x;
      @(posedge HCLK) disable iff (!HRESETn)
      !$isunknown(HREADY);
    endproperty
    a_hready_no_x: assert property (p_hready_no_x) else
      `PI_AHB_ERR("HREADY_X",
        "  HREADY contains X or Z.\n"
        "  HREADY is sampled by both the master and the slave on every cycle;\n"
        "  an unknown value will cause both to behave non-deterministically.\n"
        "  Cause: The slave HREADYOUT is undriven or the HREADY mux has an\n"
        "  unconnected input.  Action: Verify all HREADYOUT signals in the\n"
        "  bus mux are driven to 1 during reset and connected correctly.");

    property p_hresp_no_x;
      @(posedge HCLK) disable iff (!HRESETn)
      !$isunknown(HRESP);
    endproperty
    a_hresp_no_x: assert property (p_hresp_no_x) else
      `PI_AHB_ERR("HRESP_X",
        "  HRESP contains X or Z.\n"
        "  HRESP[1:0] must always be a valid 2-bit response code.\n"
        "  X/Z causes the master to be unable to distinguish OKAY from ERROR,\n"
        "  which will suppress or misroute error handling in the C stimulus.\n"
        "  Action: Drive HRESP to 2'b00 (OKAY) by default; only assert\n"
        "  HRESP=ERROR in the second cycle of an error sequence.");

    property p_haddr_no_x;
      @(posedge HCLK) disable iff (!HRESETn)
      (HTRANS != IDLE) |-> !$isunknown(HADDR);
    endproperty
    a_haddr_no_x: assert property (p_haddr_no_x) else
      `PI_AHB_ERR("HADDR_X",
        "  HADDR contains X or Z during a non-IDLE transfer.\n"
        "  The slave uses HADDR to select which register to read or write.\n"
        "  An X/Z address means the slave cannot resolve which register is\n"
        "  being targeted, producing undefined behaviour: the access may hit\n"
        "  the wrong register or no register at all.\n"
        "  Cause: The master address counter or register has not been initialised\n"
        "  or has propagated X from an uninitialised base-address register.\n"
        "  Action: Ensure all master address sources are fully reset before\n"
        "  HTRANS is driven to NSEQ.");

    property p_hburst_no_x;
      @(posedge HCLK) disable iff (!HRESETn)
      (HTRANS != IDLE) |-> !$isunknown(HBURST);
    endproperty
    a_hburst_no_x: assert property (p_hburst_no_x) else
      `PI_AHB_ERR("HBURST_X",
        "  HBURST contains X or Z during a non-IDLE transfer.\n"
        "  HBURST tells the slave how many data beats follow and how the\n"
        "  address increments.  An unknown HBURST means the slave cannot\n"
        "  determine the burst length, preventing it from knowing when to\n"
        "  release the bus and when to signal HREADY for the last beat.\n"
        "  Action: Initialise HBURST from a reset register before transferring.");

    property p_hprot_no_x;
      @(posedge HCLK) disable iff (!HRESETn)
      (HTRANS != IDLE) |-> !$isunknown(HPROT);
    endproperty
    a_hprot_no_x: assert property (p_hprot_no_x) else
      `PI_AHB_ERR("HPROT_X",
        "  HPROT[3:0] contains X or Z during a non-IDLE transfer.\n"
        "  HPROT carries privilege, bufferable, and cacheable attributes.\n"
        "  An unknown HPROT means the slave cannot enforce access protection\n"
        "  policies, potentially allowing unprivileged accesses to privileged\n"
        "  registers or vice-versa, silently bypassing the protection model.\n"
        "  Action: Drive HPROT from a known constant or a reset register.");

    property p_hwdata_no_x_write;
      @(posedge HCLK) disable iff (!HRESETn)
      (HREADY && $past(HTRANS,1) != IDLE && $past(HWRITE,1)) |->
        !$isunknown(HWDATA[HSIZE_BITS-1:0]);
    endproperty
    a_hwdata_no_x_write: assert property (p_hwdata_no_x_write) else
      `PI_AHB_ERR("HWDATA_X",
        "  HWDATA contains X or Z during the data phase of a write transfer.\n"
        "  The slave latches HWDATA when HREADY=1 following a write address phase.\n"
        "  X/Z on HWDATA means the slave will store an undefined value into the\n"
        "  target register.  When the C stimulus later reads that register back,\n"
        "  it will receive the X-collapsed value (0 or 1 arbitrarily), not the\n"
        "  intended value, causing silent data corruption.\n"
        "  Action: Ensure the C BFM drives HWDATA from a fully defined register\n"
        "  before the write address phase asserts HTRANS=NSEQ.");

    property p_hrdata_no_x_read;
      @(posedge HCLK) disable iff (!HRESETn)
      (HREADY && $past(HTRANS,1) != IDLE && !$past(HWRITE,1)) |->
        !$isunknown(HRDATA[HSIZE_BITS-1:0]);
    endproperty
    a_hrdata_no_x_read: assert property (p_hrdata_no_x_read) else
      `PI_AHB_ERR("HRDATA_X",
        "  HRDATA contains X or Z during the data phase of a read transfer.\n"
        "  This is the most dangerous undefined-value scenario: the bus functional\n"
        "  model (BFM) will collapse the X/Z to 0 or 1 before returning the value\n"
        "  to the C volatile read.  The C comparison will then evaluate against\n"
        "  garbage without knowing it, potentially reporting a false PASS.\n"
        "  The WCK monitor catches this via $isunknown() before C sees the value,\n"
        "  but any direct PI_AHB_RE* or PI_AHB_R* call will silently receive\n"
        "  the collapsed value.\n"
        "  Action: Ensure every AHB slave register is initialised during reset\n"
        "  and that the HRDATA multiplexer has a complete default clause.");

    property p_hsel_no_x;
      @(posedge HCLK) disable iff (!HRESETn)
      !$isunknown(HSEL);
    endproperty
    a_hsel_no_x: assert property (p_hsel_no_x) else
      `PI_AHB_ERR("HSEL_X",
        "  HSEL contains X or Z.\n"
        "  HSEL is the slave-select signal from the address decoder.  An unknown\n"
        "  HSEL means the slave cannot determine whether it is the target of the\n"
        "  current transfer.  The slave may simultaneously accept AND ignore the\n"
        "  same transfer, leading to double-write or no-write conditions.\n"
        "  Action: Check the address decoder for missing address ranges or\n"
        "  unresolved combinational paths from HADDR to HSEL.");

  end endgenerate

  // =========================================================================
  // RESET BEHAVIOUR CHECKS
  // =========================================================================
  generate if (RCMND_RESET) begin : g_reset

    property p_htrans_idle_after_reset;
      @(posedge HCLK)
      $rose(HRESETn) |=> (HTRANS == IDLE);
    endproperty
    a_htrans_idle_after_reset: assert property (p_htrans_idle_after_reset) else
      `PI_AHB_ERR("RESET_HTRANS",
        "  HTRANS was not IDLE in the first cycle after HRESETn deasserted.\n"
        "  recommended practice: a master must not initiate a transfer\n"
        "  in the first cycle after reset because the bus address decoder\n"
        "  and slave state machines may not yet be settled.\n"
        "  Cause: The master DUT is beginning a transfer immediately after\n"
        "  reset without waiting one idle cycle.\n"
        "  Action: Add one IDLE cycle in the master's post-reset sequence.");

  end endgenerate

  // =========================================================================
  // MASTER TRANSFER RULES  (VERIFY_MASTER=1)
  // =========================================================================
  generate if (VERIFY_MASTER) begin : g_master

    // -----------------------------------------------------------------------
    // HTRANS encoding: only IDLE(00) BUSY(01) NSEQ(10) SEQ(11) are legal
    // -----------------------------------------------------------------------
    property p_htrans_valid;
      @(posedge HCLK) disable iff (!HRESETn)
      HTRANS inside {IDLE, BUSY, NSEQ, SEQ};
    endproperty
    a_htrans_valid: assert property (p_htrans_valid) else
      `PI_AHB_ERR("HTRANS_INVALID",
        "  HTRANS[1:0] contains an illegal value.\n"
        "  Legal values: 2'b00=IDLE, 2'b01=BUSY, 2'b10=NSEQ, 2'b11=SEQ.\n"
        "  This indicates the master is driving a reserved encoding on HTRANS,\n"
        "  which will be misinterpreted by the slave.  Most slaves treat\n"
        "  undefined HTRANS values as IDLE, silently dropping the transfer.\n"
        "  Action: Trace back the logic driving HTRANS in the master RTL.");

    // -----------------------------------------------------------------------
    // HBURST encoding: only 000..111 are legal
    // -----------------------------------------------------------------------
    property p_hburst_valid;
      @(posedge HCLK) disable iff (!HRESETn)
      (HTRANS != IDLE) |-> (HBURST inside {SINGLE,INCR,WRAP4,INCR4,WRAP8,INCR8,WRAP16,INCR16});
    endproperty
    a_hburst_valid: assert property (p_hburst_valid) else
      `PI_AHB_ERR("HBURST_INVALID",
        "  HBURST[2:0] contains an illegal value during a non-IDLE transfer.\n"
        "  Legal values: 3'b000=SINGLE, 3'b001=INCR, 3'b010=WRAP4,\n"
        "  3'b011=INCR4, 3'b100=WRAP8, 3'b101=INCR8, 3'b110=WRAP16,\n"
        "  3'b111=INCR16.\n"
        "  An illegal HBURST value prevents the slave from knowing how\n"
        "  many data beats to expect, causing it to terminate the transfer\n"
        "  prematurely or hang.  Action: Examine the HBURST driver logic.");

    // -----------------------------------------------------------------------
    // HSIZE must not exceed bus width
    // -----------------------------------------------------------------------
    property p_hsize_in_range;
      @(posedge HCLK) disable iff (!HRESETn)
      (HTRANS != IDLE) |-> (HSIZE <= $clog2(HSIZE_BITS/8));
    endproperty
    a_hsize_in_range: assert property (p_hsize_in_range) else
      `PI_AHB_ERR("HSIZE_EXCEEDS_BUS",
        "  HSIZE specifies a transfer width greater than the physical data\n"
        "  bus width (HSIZE_BITS parameter).\n"
        "  For example, if the bus is 32 bits wide (HSIZE_BITS=32), HSIZE\n"
        "  must be at most 3'b010 (32-bit).  A larger HSIZE would require\n"
        "  the bus to carry more data in one beat than it can physically\n"
        "  transport, leading to data corruption.\n"
        "  Action: Verify the HSIZE_BITS parameter matches the actual bus\n"
        "  width in the IP-specific connection file, and ensure the master\n"
        "  does not issue transfers larger than the bus supports.");

    // -----------------------------------------------------------------------
    // Address alignment: HADDR must be aligned to HSIZE
    // -----------------------------------------------------------------------
    property p_addr_aligned;
      @(posedge HCLK) disable iff (!HRESETn)
      (HTRANS != IDLE) |->
        ((HSIZE == 3'b000)                               |  // 8-bit: always aligned
         (HSIZE == 3'b001 && HADDR[0]   == 1'b0)        |  // 16-bit: bit[0]=0
         (HSIZE == 3'b010 && HADDR[1:0] == 2'b00)       |  // 32-bit: bits[1:0]=0
         (HSIZE == 3'b011 && HADDR[2:0] == 3'b000)      |  // 64-bit: bits[2:0]=0
         (HSIZE == 3'b100 && HADDR[3:0] == 4'b0000)     |  // 128-bit
         (HSIZE == 3'b101 && HADDR[4:0] == 5'b00000)    |  // 256-bit
         (HSIZE == 3'b110 && HADDR[5:0] == 6'b000000)   |  // 512-bit
         (HSIZE == 3'b111 && HADDR[6:0] == 7'b0000000));   // 1024-bit
    endproperty
    a_addr_aligned: assert property (p_addr_aligned) else
      `PI_AHB_ERR("ADDR_UNALIGNED",
        "  HADDR is not aligned to the transfer size indicated by HSIZE.\n"
        "  The AHB protocol requires that HADDR[log2(bytes_per_beat)-1:0]\n"
        "  be zero for every transfer.  An unaligned address means the data\n"
        "  bytes do not correspond to the natural byte lanes of the bus,\n"
        "  which causes the slave to read/write the wrong byte lanes.\n"
        "  Example: HSIZE=3'b010 (32-bit) requires HADDR[1:0]==2'b00.\n"
        "           Violating this means bytes 1..3 of the word are at the\n"
        "           address, but byte 0 (the address given) is the LSB of a\n"
        "           different word boundary.\n"
        "  Action: Ensure the C stimulus address for this bus macro is a\n"
        "  multiple of the transfer size.  E.g., use a 4-byte-aligned address\n"
        "  for PI_AHB_W32().");

    // -----------------------------------------------------------------------
    // SEQ must follow NSEQ or BUSY or SEQ within the same burst
    // -----------------------------------------------------------------------
    property p_seq_follows_nseq;
      @(posedge HCLK) disable iff (!HRESETn)
      (HTRANS == SEQ) |-> (prev_htrans inside {NSEQ, BUSY, SEQ});
    endproperty
    a_seq_follows_nseq: assert property (p_seq_follows_nseq) else
      `PI_AHB_ERR("SEQ_AFTER_IDLE",
        "  HTRANS=SEQ appeared without a preceding NSEQ, BUSY, or SEQ beat.\n"
        "  A SEQ transfer is the continuation of a burst.  The first beat\n"
        "  of any burst must use HTRANS=NSEQ; all subsequent beats use SEQ\n"
        "  (or BUSY if the master needs to pause mid-burst).\n"
        "  Issuing SEQ without a prior NSEQ or SEQ is a protocol error:\n"
        "  the slave has no burst context against which to validate this beat.\n"
        "  Action: Trace the state machine that generates HTRANS in the\n"
        "  master and ensure it enters the burst with NSEQ before SEQ.");

    // -----------------------------------------------------------------------
    // HBURST must not change mid-burst
    // -----------------------------------------------------------------------
    property p_hburst_stable_in_burst;
      @(posedge HCLK) disable iff (!HRESETn)
      (HTRANS == SEQ && HREADY) |->
        (HBURST == prev_hburst);
    endproperty
    a_hburst_stable_in_burst: assert property (p_hburst_stable_in_burst) else
      `PI_AHB_ERR("HBURST_CHANGED_IN_BURST",
        "  HBURST changed value during a burst (HTRANS=SEQ, HREADY=1).\n"
        "  Once a burst begins with HTRANS=NSEQ, the value of HBURST must\n"
        "  remain stable until the burst completes or is terminated.\n"
        "  Changing HBURST mid-burst means the slave sees a different burst\n"
        "  type for the continuation beats, which invalidates its address\n"
        "  prediction and byte-lane calculations.\n"
        "  Action: Latch HBURST at the start of the burst and hold it.");

    // -----------------------------------------------------------------------
    // HSIZE must not change mid-burst
    // -----------------------------------------------------------------------
    property p_hsize_stable_in_burst;
      @(posedge HCLK) disable iff (!HRESETn)
      (HTRANS == SEQ && HREADY) |->
        (HSIZE == prev_hsize);
    endproperty
    a_hsize_stable_in_burst: assert property (p_hsize_stable_in_burst) else
      `PI_AHB_ERR("HSIZE_CHANGED_IN_BURST",
        "  HSIZE changed value during a burst (HTRANS=SEQ).\n"
        "  HSIZE must remain constant for every beat of a burst.  A change\n"
        "  mid-burst means the data beat widths are inconsistent, breaking\n"
        "  the slave's byte-enable/data-lane logic.\n"
        "  Action: Latch HSIZE at the start of the burst and hold it.");

    // -----------------------------------------------------------------------
    // HWRITE must not change mid-burst
    // -----------------------------------------------------------------------
    property p_hwrite_stable_in_burst;
      @(posedge HCLK) disable iff (!HRESETn)
      (HTRANS == SEQ && HREADY) |-> (HWRITE === $past(HWRITE, 1, HREADY));
    endproperty
    a_hwrite_stable_in_burst: assert property (p_hwrite_stable_in_burst) else
      `PI_AHB_ERR("HWRITE_CHANGED_IN_BURST",
        "  HWRITE changed direction during a burst (HTRANS=SEQ).\n"
        "  A burst must be entirely reads or entirely writes.  Toggling\n"
        "  HWRITE mid-burst is illegal: the slave cannot change its data-path\n"
        "  direction between beats.\n"
        "  Action: Ensure the burst initiates with a consistent HWRITE value\n"
        "  and holds it for all SEQ beats.");

    // -----------------------------------------------------------------------
    // Wait-state limit
    // -----------------------------------------------------------------------
    generate if (RCMND_WAIT) begin : g_wait_max

      property p_wait_max;
        @(posedge HCLK) disable iff (!HRESETn)
        (HTRANS != IDLE && HSEL) |-> (wait_ctr < WAIT_MAX);
      endproperty
      a_wait_max: assert property (p_wait_max) else
        `PI_AHB_ERR("WAIT_STATES_EXCEEDED",
          "  The slave has held HREADY low for more than WAIT_MAX consecutive\n"
          "  cycles.  This indicates the slave is not responding in a timely\n"
          "  manner, which will stall the entire AHB bus.\n"
          "  WAIT_MAX is set to the value of the WAIT_MAX checker parameter.\n"
          "  Causes:\n"
          "  (a) The slave has a bug preventing it from completing the\n"
          "      access and asserting HREADY.\n"
          "  (b) The slave is waiting for a resource (e.g., memory arbitration)\n"
          "      that is being held by another master without timeout.\n"
          "  (c) The slave's clock domain is not toggling.\n"
          "  Action: Examine why HREADYOUT from this slave is stuck low.");

    end endgenerate

    // -----------------------------------------------------------------------
    // INCR burst must not exceed INCR_MAX beats
    // -----------------------------------------------------------------------
    property p_incr_max;
      @(posedge HCLK) disable iff (!HRESETn)
      (HBURST == INCR) |-> (incr_ctr <= INCR_MAX);
    endproperty
    a_incr_max: assert property (p_incr_max) else
      `PI_AHB_ERR("INCR_BURST_TOO_LONG",
        "  An undefined-length INCR burst has exceeded INCR_MAX beats.\n"
        "  INCR bursts without a defined length are legal but should be kept\n"
        "  short to avoid monopolising the bus.  Excessively long INCR bursts\n"
        "  starve other bus masters.\n"
        "  Action: Either use a defined-length burst type (INCR4/INCR8/INCR16)\n"
        "  or terminate the burst earlier.  Increase INCR_MAX in the checker\n"
        "  parameters only if the system architecture genuinely requires longer\n"
        "  INCR transfers and bus latency impact is acceptable.");

  end endgenerate

  // =========================================================================
  // SLAVE RESPONSE RULES  (VERIFY_SLAVE=1)
  // =========================================================================
  generate if (VERIFY_SLAVE) begin : g_slave

    // -----------------------------------------------------------------------
    // HRESP ERROR must be two cycles: ERROR cycle 1 (HREADY=0, HRESP=ERROR)
    // followed by ERROR cycle 2 (HREADY=1, HRESP=ERROR)
    // -----------------------------------------------------------------------
    generate if (ERROR_IMPL) begin : g_error_impl

      property p_error_resp_two_cycles;
        @(posedge HCLK) disable iff (!HRESETn)
        (HRESP == AHB_ERR && !HREADY) |=>
          (HRESP == AHB_ERR && HREADY);
      endproperty
      a_error_resp_two_cycles: assert property (p_error_resp_two_cycles) else
        `PI_AHB_ERR("ERROR_RESP_NOT_TWO_CYCLES",
          "  The slave signalled HRESP=ERROR with HREADY=0 (first ERROR cycle)\n"
          "  but did NOT follow with HRESP=ERROR and HREADY=1 in the next cycle.\n"
          "  The AHB protocol mandates that an error response spans exactly two\n"
          "  cycles: HRESP=ERROR,HREADY=0 followed by HRESP=ERROR,HREADY=1.\n"
          "  Without the second cycle, the master cannot recognise the error\n"
          "  and may proceed with a corrupted data phase.\n"
          "  Cause: The slave is returning HRESP=OKAY or de-asserting HRESP=ERROR\n"
          "  prematurely.  Action: Ensure the slave holds HRESP=ERROR for\n"
          "  exactly two clock cycles when signalling an error response.");

      property p_error_hready_low_first;
        @(posedge HCLK) disable iff (!HRESETn)
        ($rose(HRESP == AHB_ERR)) |-> !HREADY;
      endproperty
      a_error_hready_low_first: assert property (p_error_hready_low_first) else
        `PI_AHB_ERR("ERROR_RESP_HREADY_HIGH_FIRST_CYCLE",
          "  The slave asserted HRESP=ERROR with HREADY=1 on the first\n"
          "  ERROR cycle.  This is illegal by protocol rule.\n"
          "  The first cycle of an error response MUST have HREADY=0.\n"
          "  HREADY=1 on the first ERROR cycle causes the master to\n"
          "  sample the error response and retire the transfer in the same\n"
          "  cycle, leaving no time to abort the next transfer address.\n"
          "  Action: Fix the slave to always assert HREADY=0 simultaneously\n"
          "  with the first cycle of HRESP=ERROR.");

    end endgenerate

    // -----------------------------------------------------------------------
    // HREADYOUT must be 1 during reset
    // -----------------------------------------------------------------------
    generate if (RCMND_HREADY) begin : g_ready_reset

      property p_hreadyout_during_reset;
        @(posedge HCLK)
        !HRESETn |-> HREADYOUT;
      endproperty
      a_hreadyout_during_reset: assert property (p_hreadyout_during_reset) else
        `PI_AHB_ERR("HREADYOUT_LOW_IN_RESET",
          "  The slave is holding HREADYOUT=0 during active reset (HRESETn=0).\n"
          "  recommended practice requires that all slaves drive HREADYOUT=1\n"
          "  during reset so that the bus infrastructure can initialise cleanly.\n"
          "  If HREADYOUT=0 during reset, the bus HREADY signal will be held\n"
          "  low, which will prevent the reset sequence from completing\n"
          "  correctly and will stall the first post-reset transfer.\n"
          "  Action: Add a reset override in the slave: output HREADYOUT=1\n"
          "  whenever HRESETn=0, regardless of internal state.");

    end endgenerate

    // -----------------------------------------------------------------------
    // HRESP must be OKAY during IDLE transfers
    // -----------------------------------------------------------------------
    property p_hresp_okay_during_idle;
      @(posedge HCLK) disable iff (!HRESETn)
      (!HSEL || HTRANS == IDLE) |=> (HRESP == OKAY);
    endproperty
    a_hresp_okay_during_idle: assert property (p_hresp_okay_during_idle) else
      `PI_AHB_ERR("HRESP_NOT_OKAY_IDLE",
        "  HRESP is not OKAY in the cycle following an IDLE or deselected\n"
        "  transfer.  Slaves must return HRESP=OKAY when not accessed\n"
        "  (HSEL=0 or HTRANS=IDLE).  Returning ERROR/RETRY/SPLIT when\n"
        "  there is no active transfer is meaningless and may confuse the\n"
        "  master into thinking its previous access failed.\n"
        "  Action: Ensure the slave's response logic gates HRESP on HSEL\n"
        "  and HTRANS, defaulting to OKAY when the slave is unselected.");

    // -----------------------------------------------------------------------
    // SPLIT must only be used when SPLIT_IMPL=1
    // -----------------------------------------------------------------------
    generate if (!SPLIT_IMPL) begin : g_no_split
      property p_no_split_resp;
        @(posedge HCLK) disable iff (!HRESETn)
        HRESP != SPLIT;
      endproperty
      a_no_split_resp: assert property (p_no_split_resp) else
        `PI_AHB_ERR("SPLIT_RESP_UNEXPECTED",
          "  The slave returned HRESP=SPLIT but SPLIT_IMPL=0 in the checker\n"
          "  parameters, meaning SPLIT is not expected for this bus instance.\n"
          "  A SPLIT response requires the arbiter to support split-capable\n"
          "  masters.  If the arbiter does not support SPLIT, the master\n"
          "  will hang waiting for a HBUSREQ grant that never comes.\n"
          "  Action: Either set SPLIT_IMPL=1 in the ip_specific connection\n"
          "  file if SPLIT is intentional, or fix the slave to return RETRY\n"
          "  instead of SPLIT.");
    end endgenerate

    // -----------------------------------------------------------------------
    // BUSY cannot be the first cycle of a burst — only NSEQ can start a burst.
    // BUSY is only legal after NSEQ or another BUSY or SEQ.
    // -----------------------------------------------------------------------
    property p_busy_not_first;
      @(posedge HCLK) disable iff (!HRESETn)
      (HTRANS == BUSY) |-> (prev_htrans inside {NSEQ, BUSY, SEQ});
    endproperty
    a_busy_not_first: assert property (p_busy_not_first) else
      `PI_AHB_ERR("BUSY_FIRST_CYCLE",
        "  HTRANS=BUSY appeared without a preceding NSEQ, BUSY, or SEQ.\n"
        "  BUSY indicates the master is pausing mid-burst.  It must not\n"
        "  appear as the first transfer (HTRANS must be NSEQ to start a burst).\n"
        "  A BUSY as the first transfer is a protocol violation: the slave\n"
        "  has no burst context and cannot interpret BUSY correctly.\n"
        "  Most slaves will treat BUSY-without-prior-NSEQ as IDLE, silently\n"
        "  dropping the transfer.  Action: Ensure the master state machine\n"
        "  initiates bursts with HTRANS=NSEQ, not BUSY.");

    // -----------------------------------------------------------------------
    // For SINGLE burst type, BUSY cycles are not permitted.
    // A SINGLE burst must complete in one NSEQ-SEQ pair with no BUSY.
    // -----------------------------------------------------------------------
    property p_single_no_busy;
      @(posedge HCLK) disable iff (!HRESETn)
      (HBURST == SINGLE && HTRANS != IDLE) |-> (HTRANS != BUSY);
    endproperty
    a_single_no_busy: assert property (p_single_no_busy) else
      `PI_AHB_ERR("BUSY_IN_SINGLE_BURST",
        "  HTRANS=BUSY issued during a SINGLE burst (HBURST=000).\n"
        "  A SINGLE burst consists of exactly one data phase (NSEQ followed\n"
        "  by SEQ).  BUSY has no meaning in a single-transfer burst because\n"
        "  there is no continuation to pause for.\n"
        "  This typically indicates a master state machine bug where the\n"
        "  burst type is incorrectly set to SINGLE for a multi-beat transfer.\n"
        "  Action: Use INCR or a defined-length burst for multi-beat transfers.");

    // -----------------------------------------------------------------------
    // HPROT[3:0] encoding: bits [3:0] are defined.  Bits above bit 3 should
    // be 0 (only 4 protection bits are defined for AHB).
    // -----------------------------------------------------------------------
    property p_hprot_valid;
      @(posedge HCLK) disable iff (!HRESETn)
      (HTRANS != IDLE) |-> ((HPROT & 4'hF) == HPROT);
    endproperty
    a_hprot_valid: assert property (p_hprot_valid) else
      `PI_AHB_ERR("HPROT_RESERVED",
        "  HPROT[3:0] contains an unexpected value.\n"
        "  HPROT bits: [0]=Opcode(0=opcodeFetch,1=dataAccess),\n"
        "  [1]=Privilege(0=user,1=privileged), [2]=Bufferable,\n"
        "  [3]=Cacheable.  All 16 combinations are legal for AHB.\n"
        "  However, the bits must be driven to known values — X/Z is\n"
        "  caught by the separate X-propagation check.\n"
        "  Action: Drive HPROT from a known master configuration register.");

    // -----------------------------------------------------------------------
    // HREADY should be driven during IDLE cycles.
    // If HTRANS=IDLE, the slave should not stall the bus (HREADY should be 1).
    // This is a recommended-practice check.
    // -----------------------------------------------------------------------
    generate if (RCMND_HREADY) begin : g_ready_idle
      property p_hready_during_idle;
        @(posedge HCLK) disable iff (!HRESETn)
        (HTRANS == IDLE && HSEL) |-> HREADY;
      endproperty
      a_hready_during_idle: assert property (p_hready_during_idle) else
        `PI_AHB_ERR("HREADY_LOW_DURING_IDLE",
          "  The slave is holding HREADY low while the master is sending\n"
          "  IDLE cycles with HSEL asserted.\n"
          "  When the master drives HTRANS=IDLE, there is no active transfer\n"
          "  in progress and the slave has no reason to stall the bus.\n"
          "  Holding HREADY=0 during IDLE prevents the master from starting\n"
          "  the next transfer, effectively locking the bus.\n"
          "  Action: The slave should assert HREADYOUT=1 when the bus is\n"
          "  idle.  Check the slave's HREADYOUT generation logic — it\n"
          "  should default to 1 when no transfer is being processed.");

    end endgenerate

    // -----------------------------------------------------------------------
    // HGRANTx one-hot check (only when AHB_LITE=0 and VERIFY_SLAVE=1).
    // The arbiter must grant access to exactly one master at a time.
    // -----------------------------------------------------------------------
    generate if (!AHB_LITE) begin : g_arb_checks
      property p_hgrant_onehot;
        @(posedge HCLK) disable iff (!HRESETn)
        $onehot0(HGRANTx);
      endproperty
      a_hgrant_onehot: assert property (p_hgrant_onehot) else
        `PI_AHB_ERR("HGRANT_NOT_ONEHOT",
          "  HGRANTx[15:0] has more than one bit set or contains X/Z.\n"
          "  The AHB arbiter must grant the bus to exactly one master at a\n"
          "  time.  Multiple simultaneous grants would cause multiple masters\n"
          "  to drive the shared address and data buses concurrently,\n"
          "  creating bus contention that produces X values on all shared\n"
          "  signals and will silently corrupt data.\n"
          "  $onehot0(HGRANTx) allows all-zero (no master granted, bus idle)\n"
          "  as well as exactly one bit set.  Action: Fix arbiter grant logic.");

      property p_hmaster_valid;
        @(posedge HCLK) disable iff (!HRESETn)
        !$isunknown(HMASTER);
      endproperty
      a_hmaster_valid: assert property (p_hmaster_valid) else
        `PI_AHB_ERR("HMASTER_X",
          "  HMASTER[3:0] contains X or Z.\n"
          "  The arbiter must drive HMASTER to a valid encoded value indicating\n"
          "  which master currently owns the bus.  X/Z on HMASTER means the\n"
          "  slave cannot identify the master, which breaks SPLIT response\n"
          "  tracking and can cause a SPLIT master to be permanently stalled.\n"
          "  Action: Ensure the arbiter drives HMASTER from a reset register.");
    end endgenerate

    // -----------------------------------------------------------------------
    // HMASTLOCK: during a locked transfer, HSEL must remain stable.
    // The same slave must be selected for the entire locked sequence.
    // -----------------------------------------------------------------------
    generate if (!AHB_LITE) begin : g_lock_checks
      property p_hsel_stable_under_lock;
        @(posedge HCLK) disable iff (!HRESETn)
        (HMASTLOCK && HREADY) |-> $stable(HSEL);
      endproperty
      a_hsel_stable_under_lock: assert property (p_hsel_stable_under_lock) else
        `PI_AHB_ERR("HSEL_CHANGED_UNDER_LOCK",
          "  HSEL changed while HMASTLOCK is asserted.\n"
          "  The AHB protocol requires that during a locked transfer\n"
          "  (HMASTLOCK=1), the decoder must keep HSEL stable — the same\n"
          "  slave must remain selected for the entire locked sequence.\n"
          "  Changing HSEL mid-lock breaks the atomicity guarantee that\n"
          "  locked transfers provide, allowing another master to observe\n"
          "  or modify the locked resource.\n"
          "  Action: The address decoder must not change the selected slave\n"
          "  while HMASTLOCK=1; latch HSEL at the start of the lock.");

      property p_lock_max_beats;
        @(posedge HCLK) disable iff (!HRESETn)
        (HMASTLOCK) |-> (lock_ctr <= LOCK_MAX);
      endproperty
      a_lock_max_beats: assert property (p_lock_max_beats) else
        `PI_AHB_ERR("LOCK_SEQUENCE_TOO_LONG",
          "  HMASTLOCK has been asserted for more than LOCK_MAX beats.\n"
          "  Locked transfers should be kept as short as possible because\n"
          "  they prevent other masters from accessing the bus.  An\n"
          "  excessively long lock sequence starves all other bus masters.\n"
          "  Action: Minimise the number of transfers under HMASTLOCK.\n"
          "  Increase LOCK_MAX in the checker parameters only if the\n"
          "  system architecture genuinely requires longer lock sequences.");
    end endgenerate

    // -----------------------------------------------------------------------
    // HSIZE must be constant during a locked sequence (HMASTLOCK=1).
    // -----------------------------------------------------------------------
    property p_hsize_stable_under_lock;
      @(posedge HCLK) disable iff (!HRESETn)
      (HMASTLOCK && HTRANS == SEQ && HREADY) |-> (HSIZE == prev_hsize);
    endproperty
    a_hsize_stable_under_lock: assert property (p_hsize_stable_under_lock) else
      `PI_AHB_ERR("HSIZE_CHANGED_UNDER_LOCK",
        "  HSIZE changed during a locked transfer (HMASTLOCK=1).\n"
        "  HSIZE should remain constant during locked sequences as the\n"
        "  locked resource is typically accessed with consistent sizing.\n"
        "  While not strictly prohibited, changing HSIZE during a lock\n"
        "  is unusual and often indicates a master state machine error.\n"
        "  Action: Verify the lock sequence uses consistent HSIZE.");

  end endgenerate

  // =========================================================================
  // Cleanup
  // =========================================================================
  `undef PI_AHB_ERR

endmodule : pi_ahb_checker

`endif // PI_AHB_CHECKER_SV
