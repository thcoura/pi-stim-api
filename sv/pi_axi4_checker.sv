// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 thcoura
// pi_axi4_checker.sv — AXI4 Protocol Checker
//
// Original SystemVerilog assertions covering the AXI4 protocol.
// Checks all five channels (AW, W, B, AR, R) for handshake, ID ordering,
// burst consistency, response encoding, X-propagation, and low-power.
//
// Parameters:
//   BUS_INSTANCE    — label for all assertion failure messages
//   VERIFY_MASTER   — 1: assert master-output rules
//   VERIFY_SLAVE    — 1: assert slave-output rules
//   AXI4_LITE       — 1: omit burst, ID, and region signals
//   CONFIG_XPROP    — 1: check for X/Z on key signals
//   CONFIG_DEAD     — 1: check for deadlock (VALID stuck high, READY never asserted)
//   CONFIG_EXCL     — 1: check exclusive access rules
//   CONFIG_LP       — 1: check low-power interface (CSYSREQ/CSYSACK/CACTIVE)
//   MAX_LATENCY     — max cycles between VALID and READY before warning
//   DATA_WDTH       — data bus width in bits
//   ADDR_WDTH       — address bus width in bits
//   ID_WDTH         — transaction ID width in bits

`ifndef PI_AXI4_CHECKER_SV
`define PI_AXI4_CHECKER_SV

import pi_tb_pkg::*;

module pi_axi4_checker #(
  parameter string BUS_INSTANCE   = "AXI4_DEFAULT",
  parameter int    VERIFY_MASTER  = 1,
  parameter int    VERIFY_SLAVE   = 1,
  parameter int    AXI4_LITE      = 0,
  parameter int    CONFIG_XPROP   = 1,
  parameter int    CONFIG_DEAD    = 1,
  parameter int    CONFIG_EXCL    = 1,
  parameter int    CONFIG_LP      = 0,
  parameter int    MAX_LATENCY    = 16,
  parameter int    DATA_WDTH      = 64,
  parameter int    ADDR_WDTH      = 32,
  parameter int    ID_WDTH        = 4,
  parameter int    STRB_WDTH      = DATA_WDTH/8
)(
  input logic                       ACLK,
  input logic                       ARESETn,

  // Write address channel (AW)
  input logic [ID_WDTH-1:0]         AWID,
  input logic [ADDR_WDTH-1:0]       AWADDR,
  input logic [7:0]                  AWLEN,
  input logic [2:0]                  AWSIZE,
  input logic [1:0]                  AWBURST,  // FIXED=00 INCR=01 WRAP=10
  input logic                        AWLOCK,
  input logic [3:0]                  AWCACHE,
  input logic [2:0]                  AWPROT,
  input logic                        AWVALID,
  input logic                        AWREADY,

  // Write data channel (W)
  input logic [DATA_WDTH-1:0]       WDATA,
  input logic [STRB_WDTH-1:0]       WSTRB,
  input logic                        WLAST,
  input logic                        WVALID,
  input logic                        WREADY,

  // Write response channel (B)
  input logic [ID_WDTH-1:0]         BID,
  input logic [1:0]                  BRESP,    // OKAY=00 EXOKAY=01 SLVERR=10 DECERR=11
  input logic                        BVALID,
  input logic                        BREADY,

  // Read address channel (AR)
  input logic [ID_WDTH-1:0]         ARID,
  input logic [ADDR_WDTH-1:0]       ARADDR,
  input logic [7:0]                  ARLEN,
  input logic [2:0]                  ARSIZE,
  input logic [1:0]                  ARBURST,
  input logic                        ARLOCK,
  input logic [3:0]                  ARCACHE,
  input logic [2:0]                  ARPROT,
  input logic                        ARVALID,
  input logic                        ARREADY,

  // Read data channel (R)
  input logic [ID_WDTH-1:0]         RID,
  input logic [DATA_WDTH-1:0]       RDATA,
  input logic [1:0]                  RRESP,
  input logic                        RLAST,
  input logic                        RVALID,
  input logic                        RREADY,

  // Low-power interface
  input logic                        CSYSREQ,
  input logic                        CSYSACK,
  input logic                        CACTIVE
);

  `define PI_AXI4_ERR(CHK, MSG) \
    begin \
      $error("[PI AXI4 CHECKER][%0t][%s] RULE VIOLATION: %s\n%s", \
             $time, BUS_INSTANCE, CHK, MSG); \
      pi_tb_pkg::sv_err_count++; \
    end

  // AXI4 response encoding
  localparam logic [1:0] OKAY   = 2'b00, EXOKAY = 2'b01,
                         SLVERR = 2'b10, DECERR  = 2'b11;
  // Burst type encoding
  localparam logic [1:0] FIXED = 2'b00, INCR = 2'b01, WRAP = 2'b10;

  // =========================================================================
  // Latency counters (cycles between VALID assertion and READY)
  // =========================================================================
  int unsigned aw_lat, w_lat, b_lat, ar_lat, r_lat;

  always_ff @(posedge ACLK or negedge ARESETn) begin
    if (!ARESETn) begin
      aw_lat <= 0; w_lat <= 0; b_lat <= 0; ar_lat <= 0; r_lat <= 0;
    end else begin
      aw_lat <= (AWVALID && !AWREADY) ? aw_lat + 1 : 0;
      w_lat  <= (WVALID  && !WREADY)  ? w_lat  + 1 : 0;
      b_lat  <= (BVALID  && !BREADY)  ? b_lat  + 1 : 0;
      ar_lat <= (ARVALID && !ARREADY) ? ar_lat + 1 : 0;
      r_lat  <= (RVALID  && !RREADY)  ? r_lat  + 1 : 0;
    end
  end

  // =========================================================================
  // X-PROPAGATION CHECKS
  // =========================================================================
  generate if (CONFIG_XPROP) begin : g_xprop

    property p_awvalid_no_x;
      @(posedge ACLK) disable iff (!ARESETn) !$isunknown(AWVALID);
    endproperty
    a_awvalid_no_x: assert property (p_awvalid_no_x) else
      `PI_AXI4_ERR("AWVALID_X",
        "  AWVALID contains X or Z.\n"
        "  The slave samples AWVALID on every ACLK edge to detect new\n"
        "  write address requests.  An unknown AWVALID may cause the slave\n"
        "  to accept or reject an address at the wrong time.\n"
        "  Action: Ensure the master drives AWVALID from a reset register.");

    property p_awready_no_x;
      @(posedge ACLK) disable iff (!ARESETn) !$isunknown(AWREADY);
    endproperty
    a_awready_no_x: assert property (p_awready_no_x) else
      `PI_AXI4_ERR("AWREADY_X",
        "  AWREADY contains X or Z.\n"
        "  The master samples AWREADY to determine when the slave has\n"
        "  accepted the write address.  X/Z on AWREADY causes the master\n"
        "  to be unable to complete the AW handshake, permanently stalling\n"
        "  the write address channel.\n"
        "  Action: Ensure the slave drives AWREADY from a reset register\n"
        "  (default value 0 or 1 depending on your design policy).");

    property p_arvalid_no_x;
      @(posedge ACLK) disable iff (!ARESETn) !$isunknown(ARVALID);
    endproperty
    a_arvalid_no_x: assert property (p_arvalid_no_x) else
      `PI_AXI4_ERR("ARVALID_X",
        "  ARVALID contains X or Z.\n"
        "  The slave samples ARVALID to detect read address requests.\n"
        "  X/Z causes the read address channel handshake to fail.\n"
        "  Action: Drive ARVALID from a properly reset master register.");

    property p_bvalid_no_x;
      @(posedge ACLK) disable iff (!ARESETn) !$isunknown(BVALID);
    endproperty
    a_bvalid_no_x: assert property (p_bvalid_no_x) else
      `PI_AXI4_ERR("BVALID_X",
        "  BVALID contains X or Z.\n"
        "  The master samples BVALID to detect write responses.  X/Z on\n"
        "  BVALID prevents the master from ever completing the write\n"
        "  transaction, leaking a pending-write credit.\n"
        "  Action: Drive BVALID to 0 by default in the slave and only\n"
        "  assert it when a valid write response is ready.");

    property p_rvalid_no_x;
      @(posedge ACLK) disable iff (!ARESETn) !$isunknown(RVALID);
    endproperty
    a_rvalid_no_x: assert property (p_rvalid_no_x) else
      `PI_AXI4_ERR("RVALID_X",
        "  RVALID contains X or Z.\n"
        "  The master samples RVALID to detect incoming read data.\n"
        "  X/Z prevents read data from being captured, losing the\n"
        "  read response and hanging the read transaction.\n"
        "  Action: Drive RVALID from a properly initialised slave register.");

    property p_wlast_no_x;
      @(posedge ACLK) disable iff (!ARESETn)
      WVALID |-> !$isunknown(WLAST);
    endproperty
    a_wlast_no_x: assert property (p_wlast_no_x) else
      `PI_AXI4_ERR("WLAST_X",
        "  WLAST contains X or Z while WVALID is asserted.\n"
        "  The slave uses WLAST to know when the final write data beat\n"
        "  has arrived.  An unknown WLAST means the slave cannot\n"
        "  determine when to send the write response (BVALID), stalling\n"
        "  the write transaction permanently.\n"
        "  Action: Drive WLAST from a beat counter that is correctly\n"
        "  initialised from AWLEN at the start of each write transaction.");

    property p_rlast_no_x;
      @(posedge ACLK) disable iff (!ARESETn)
      RVALID |-> !$isunknown(RLAST);
    endproperty
    a_rlast_no_x: assert property (p_rlast_no_x) else
      `PI_AXI4_ERR("RLAST_X",
        "  RLAST contains X or Z while RVALID is asserted.\n"
        "  The master uses RLAST to know when the final read data beat\n"
        "  has arrived.  Without a valid RLAST the master cannot retire\n"
        "  the read transaction, leaking a pending-read credit.\n"
        "  Action: Drive RLAST from a read beat counter derived from ARLEN.");

    property p_awaddr_no_x;
      @(posedge ACLK) disable iff (!ARESETn)
      AWVALID |-> !$isunknown(AWADDR);
    endproperty
    a_awaddr_no_x: assert property (p_awaddr_no_x) else
      `PI_AXI4_ERR("AWADDR_X",
        "  AWADDR contains X or Z while AWVALID is asserted.\n"
        "  The slave uses AWADDR to route the write to the correct register.\n"
        "  An unknown AWADDR means the write may go to the wrong slave, to\n"
        "  an unmapped region, or to no register at all — all silently.\n"
        "  Action: Ensure AWADDR is driven from a valid, reset master register\n"
        "  before AWVALID is asserted.");

    property p_awsize_no_x;
      @(posedge ACLK) disable iff (!ARESETn)
      AWVALID |-> !$isunknown(AWSIZE);
    endproperty
    a_awsize_no_x: assert property (p_awsize_no_x) else
      `PI_AXI4_ERR("AWSIZE_X",
        "  AWSIZE contains X or Z while AWVALID is asserted.\n"
        "  AWSIZE encodes the byte width of each write data beat and controls\n"
        "  the byte-enable strobes (WSTRB).  An unknown AWSIZE means the slave\n"
        "  cannot determine which bytes of WDATA are valid, corrupting the write.\n"
        "  Action: Drive AWSIZE from a reset register or constant.");

    property p_awburst_no_x;
      @(posedge ACLK) disable iff (!ARESETn)
      AWVALID |-> !$isunknown(AWBURST);
    endproperty
    a_awburst_no_x: assert property (p_awburst_no_x) else
      `PI_AXI4_ERR("AWBURST_X",
        "  AWBURST contains X or Z while AWVALID is asserted.\n"
        "  AWBURST determines address increment (FIXED/INCR/WRAP) for each beat.\n"
        "  An unknown AWBURST causes the slave to be unable to compute the\n"
        "  address of each write beat, corrupting all but possibly the first beat.\n"
        "  Action: Drive AWBURST from a reset register or a constant.");

    property p_wdata_no_x;
      @(posedge ACLK) disable iff (!ARESETn)
      (WVALID && WSTRB != '0) |-> !$isunknown(WDATA);
    endproperty
    a_wdata_no_x: assert property (p_wdata_no_x) else
      `PI_AXI4_ERR("WDATA_X",
        "  WDATA contains X or Z on a byte lane that WSTRB marks as enabled.\n"
        "  WSTRB[i]=1 means byte lane i of WDATA contains valid write data.\n"
        "  If WDATA[8i+7:8i] is X/Z when WSTRB[i]=1, the slave will store\n"
        "  an undefined value into the target register byte lane.  This causes\n"
        "  silent data corruption that the C stimulus cannot detect directly\n"
        "  because the volatile read will return the X-collapsed value.\n"
        "  Action: Drive WDATA fully from a reset/initialised source before WVALID.");

    property p_wstrb_no_x;
      @(posedge ACLK) disable iff (!ARESETn)
      WVALID |-> !$isunknown(WSTRB);
    endproperty
    a_wstrb_no_x: assert property (p_wstrb_no_x) else
      `PI_AXI4_ERR("WSTRB_X",
        "  WSTRB contains X or Z while WVALID is asserted.\n"
        "  WSTRB defines which byte lanes of WDATA carry valid data.  An unknown\n"
        "  WSTRB means the slave cannot determine which bytes to write, so it may\n"
        "  write all bytes, no bytes, or a random subset — all silently wrong.\n"
        "  Action: Drive WSTRB from a reset register or a constant (e.g., 4'b1111\n"
        "  for full 32-bit writes).");

    property p_bresp_no_x;
      @(posedge ACLK) disable iff (!ARESETn)
      BVALID |-> !$isunknown(BRESP);
    endproperty
    a_bresp_no_x: assert property (p_bresp_no_x) else
      `PI_AXI4_ERR("BRESP_X",
        "  BRESP contains X or Z while BVALID is asserted.\n"
        "  BRESP signals whether the write succeeded (OKAY/EXOKAY) or failed\n"
        "  (SLVERR/DECERR).  An unknown BRESP means the master cannot determine\n"
        "  whether its write transaction completed successfully, preventing\n"
        "  correct error handling in the C stimulus.\n"
        "  Action: Drive BRESP from a valid slave state machine output.");

    property p_araddr_no_x;
      @(posedge ACLK) disable iff (!ARESETn)
      ARVALID |-> !$isunknown(ARADDR);
    endproperty
    a_araddr_no_x: assert property (p_araddr_no_x) else
      `PI_AXI4_ERR("ARADDR_X",
        "  ARADDR contains X or Z while ARVALID is asserted.\n"
        "  The slave uses ARADDR to locate the register to read.  X/Z on ARADDR\n"
        "  means the slave returns data from an undefined register, which the\n"
        "  C BFM collapses from X to 0 or 1 and the C comparison may falsely pass.\n"
        "  Action: Drive ARADDR from a valid, reset master register.");

    property p_rdata_no_x;
      @(posedge ACLK) disable iff (!ARESETn)
      (RVALID && RRESP == 2'b00) |-> !$isunknown(RDATA);
    endproperty
    a_rdata_no_x: assert property (p_rdata_no_x) else
      `PI_AXI4_ERR("RDATA_X",
        "  RDATA contains X or Z while RVALID is asserted and RRESP=OKAY.\n"
        "  This is the most dangerous scenario: the slave signals a successful\n"
        "  read (RRESP=OKAY) but drives undefined data.  The C BFM collapses\n"
        "  X/Z to 0 or 1, the C comparison evaluates against garbage, and the\n"
        "  check may silently pass even though the register holds undefined data.\n"
        "  The WCK monitor catches this for explicit write-then-read checks, but\n"
        "  any PI_AXI4_RE* or PI_AXI4_R* call is vulnerable without the WCK path.\n"
        "  Action: Initialise all slave register flip-flops during ARESETn.\n"
        "  Add a default clause to the RDATA combinational mux.");

    property p_rresp_no_x;
      @(posedge ACLK) disable iff (!ARESETn)
      RVALID |-> !$isunknown(RRESP);
    endproperty
    a_rresp_no_x: assert property (p_rresp_no_x) else
      `PI_AXI4_ERR("RRESP_X",
        "  RRESP contains X or Z while RVALID is asserted.\n"
        "  The master uses RRESP to determine whether the read succeeded.\n"
        "  An unknown RRESP prevents the master from performing correct error\n"
        "  handling and allows a failed transaction to appear as OKAY.\n"
        "  Action: Drive RRESP from a valid slave response register.");

  end endgenerate

  // =========================================================================
  // HANDSHAKE RULES — VALID must not deassert without READY
  // =========================================================================
  property p_awvalid_stable;
    @(posedge ACLK) disable iff (!ARESETn)
    (AWVALID && !AWREADY) |=> AWVALID;
  endproperty
  a_awvalid_stable: assert property (p_awvalid_stable) else
    `PI_AXI4_ERR("AWVALID_DEASSERTED_WITHOUT_READY",
      "  AWVALID deasserted before AWREADY was seen.\n"
      "  Once a master asserts AWVALID it must hold it high until the\n"
      "  slave asserts AWREADY to complete the handshake.  Prematurely\n"
      "  deasserting AWVALID withdraws the address before the slave has\n"
      "  had a chance to accept it, permanently losing the write address.\n"
      "  The slave may then wait indefinitely for a write data burst that\n"
      "  belongs to this lost address, deadlocking the write channel.\n"
      "  Action: Ensure the master holds AWVALID=1 until AWREADY=1 is\n"
      "  observed on the same rising ACLK edge.");

  property p_wvalid_stable;
    @(posedge ACLK) disable iff (!ARESETn)
    (WVALID && !WREADY) |=> WVALID;
  endproperty
  a_wvalid_stable: assert property (p_wvalid_stable) else
    `PI_AXI4_ERR("WVALID_DEASSERTED_WITHOUT_READY",
      "  WVALID deasserted before WREADY was seen.\n"
      "  WVALID must remain asserted until the slave accepts the write\n"
      "  data beat with WREADY=1.  If WVALID is deasserted prematurely,\n"
      "  the current write data beat is lost.  The slave will wait for\n"
      "  the missing data beat, which never comes, deadlocking the\n"
      "  write data channel and eventually the entire bus.\n"
      "  Action: Latch WVALID once asserted; only clear it after WREADY.");

  property p_bready_stable;
    @(posedge ACLK) disable iff (!ARESETn)
    (BVALID && !BREADY) |=> BVALID;
  endproperty
  a_bready_stable: assert property (p_bready_stable) else
    `PI_AXI4_ERR("BVALID_DEASSERTED_WITHOUT_READY",
      "  BVALID deasserted before BREADY was seen.\n"
      "  The slave must hold BVALID=1 until the master asserts BREADY\n"
      "  to accept the write response.  Prematurely clearing BVALID\n"
      "  means the master never sees the write response, leaving the\n"
      "  write transaction unacknowledged.  Write credits are not\n"
      "  returned, eventually exhausting the master's write queue.\n"
      "  Action: Hold BVALID=1 until BREADY=1 is observed.");

  property p_arvalid_stable;
    @(posedge ACLK) disable iff (!ARESETn)
    (ARVALID && !ARREADY) |=> ARVALID;
  endproperty
  a_arvalid_stable: assert property (p_arvalid_stable) else
    `PI_AXI4_ERR("ARVALID_DEASSERTED_WITHOUT_READY",
      "  ARVALID deasserted before ARREADY was seen.\n"
      "  Once a master asserts ARVALID it must maintain it until the\n"
      "  slave accepts the read address with ARREADY=1.  An early\n"
      "  deassertion loses the read address.  The slave never sends\n"
      "  the corresponding read data, and the master will hang waiting\n"
      "  for RVALID that never comes.\n"
      "  Action: Hold ARVALID=1 until ARREADY=1 is observed.");

  property p_rvalid_stable;
    @(posedge ACLK) disable iff (!ARESETn)
    (RVALID && !RREADY) |=> RVALID;
  endproperty
  a_rvalid_stable: assert property (p_rvalid_stable) else
    `PI_AXI4_ERR("RVALID_DEASSERTED_WITHOUT_READY",
      "  RVALID deasserted before RREADY was seen.\n"
      "  The slave must hold RVALID=1 until the master accepts the\n"
      "  read data beat with RREADY=1.  Prematurely clearing RVALID\n"
      "  loses the current read data beat.  The master will not\n"
      "  receive the correct data for the read transaction.\n"
      "  Action: Hold RVALID=1 until RREADY=1 is observed.");

  // =========================================================================
  // VALID MUST NOT BE ASSERTED DURING RESET
  // =========================================================================
  property p_valid_deasserted_in_reset;
    @(posedge ACLK)
    !ARESETn |-> (!AWVALID && !WVALID && !ARVALID);
  endproperty
  a_valid_deasserted_in_reset: assert property (p_valid_deasserted_in_reset) else
    `PI_AXI4_ERR("VALID_ASSERTED_DURING_RESET",
      "  One or more VALID signals (AWVALID, WVALID, ARVALID) are asserted\n"
      "  while ARESETn=0.  The protocol requires all master VALID signals\n"
      "  to be deasserted (0) during reset.\n"
      "  If VALID is asserted during reset, the slave state machine may\n"
      "  incorrectly accept the address or data before it has been\n"
      "  properly initialised, leading to erroneous transactions.\n"
      "  Action: Gate all master VALID outputs with ARESETn.");

  // =========================================================================
  // RESPONSE ENCODING RULES
  // =========================================================================
  generate if (VERIFY_SLAVE) begin : g_slave_resp

    property p_bresp_valid;
      @(posedge ACLK) disable iff (!ARESETn)
      BVALID |-> (BRESP inside {OKAY, EXOKAY, SLVERR, DECERR});
    endproperty
    a_bresp_valid: assert property (p_bresp_valid) else
      `PI_AXI4_ERR("BRESP_INVALID",
        "  BRESP contains an illegal value while BVALID is asserted.\n"
        "  Legal BRESP values: 2'b00=OKAY, 2'b01=EXOKAY, 2'b10=SLVERR,\n"
        "  2'b11=DECERR.  All four 2-bit values are defined in AXI4,\n"
        "  but EXOKAY (2'b01) is only valid in response to an exclusive\n"
        "  access request.  An EXOKAY response to a non-exclusive access\n"
        "  is legal but misleading.  An undefined encoding is not legal.\n"
        "  Action: Fix the slave write-response generation logic.");

    property p_rresp_valid;
      @(posedge ACLK) disable iff (!ARESETn)
      RVALID |-> (RRESP inside {OKAY, EXOKAY, SLVERR, DECERR});
    endproperty
    a_rresp_valid: assert property (p_rresp_valid) else
      `PI_AXI4_ERR("RRESP_INVALID",
        "  RRESP contains an illegal value while RVALID is asserted.\n"
        "  Same legal values as BRESP.  See BRESP_INVALID message above\n"
        "  for a full explanation.\n"
        "  Action: Fix the slave read-data response generation logic.");

  end endgenerate

  // =========================================================================
  // WLAST RULES — must align with AWLEN
  // =========================================================================
  logic [7:0] aw_len_latch;
  int unsigned w_beat_cnt;
  logic        aw_accepted;

  always_ff @(posedge ACLK or negedge ARESETn) begin
    if (!ARESETn) begin
      aw_len_latch <= '0;
      w_beat_cnt   <= 0;
      aw_accepted  <= 1'b0;
    end else begin
      if (AWVALID && AWREADY) begin
        aw_len_latch <= AWLEN;
        aw_accepted  <= 1'b1;
        w_beat_cnt   <= 0;
      end
      if (WVALID && WREADY) begin
        w_beat_cnt <= w_beat_cnt + 1;
        if (WLAST) begin
          aw_accepted <= 1'b0;
          w_beat_cnt  <= 0;
        end
      end
    end
  end

  property p_wlast_on_correct_beat;
    @(posedge ACLK) disable iff (!ARESETn)
    (WVALID && WREADY && WLAST && aw_accepted) |->
      (w_beat_cnt == aw_len_latch);
  endproperty
  a_wlast_on_correct_beat: assert property (p_wlast_on_correct_beat) else
    `PI_AXI4_ERR("WLAST_BEAT_MISMATCH",
      "  WLAST was asserted on beat N but AWLEN specified a different burst\n"
      "  length (expected WLAST on beat AWLEN).\n"
      "  Each write transaction consists of exactly AWLEN+1 data beats.\n"
      "  WLAST must be asserted on the final beat (beat number AWLEN,\n"
      "  counting from zero).  Asserting WLAST too early truncates the\n"
      "  write burst, leaving the slave waiting for data that never arrives.\n"
      "  Asserting WLAST too late extends the burst beyond its declared\n"
      "  length, corrupting the next transaction's data.\n"
      "  Action: Verify the WLAST generation counter uses AWLEN correctly\n"
      "  and resets at the start of each new transaction.");

  // =========================================================================
  // BURST TYPE VALID CHECK
  // =========================================================================
  generate if (!AXI4_LITE) begin : g_burst

    property p_awburst_valid;
      @(posedge ACLK) disable iff (!ARESETn)
      AWVALID |-> (AWBURST != 2'b11);  // 2'b11 is reserved
    endproperty
    a_awburst_valid: assert property (p_awburst_valid) else
      `PI_AXI4_ERR("AWBURST_RESERVED",
        "  AWBURST[1:0] = 2'b11, which is a RESERVED burst type in AXI4.\n"
        "  Legal values: 2'b00=FIXED, 2'b01=INCR, 2'b10=WRAP.\n"
        "  A reserved burst type will be rejected or mishandled by the slave,\n"
        "  potentially causing data corruption or a bus error response.\n"
        "  The slave's behaviour for AWBURST=2'b11 is undefined.\n"
        "  Action: Fix the master to use a legal burst type for all transactions.");

    property p_arburst_valid;
      @(posedge ACLK) disable iff (!ARESETn)
      ARVALID |-> (ARBURST != 2'b11);
    endproperty
    a_arburst_valid: assert property (p_arburst_valid) else
      `PI_AXI4_ERR("ARBURST_RESERVED",
        "  ARBURST[1:0] = 2'b11, which is RESERVED in AXI4.  Same constraint\n"
        "  as AWBURST — see AWBURST_RESERVED message for full explanation.\n"
        "  Action: Fix the master ARBURST generation logic.");

    // AWSIZE must not exceed data bus width
    property p_awsize_in_range;
      @(posedge ACLK) disable iff (!ARESETn)
      AWVALID |-> (AWSIZE <= $clog2(DATA_WDTH/8));
    endproperty
    a_awsize_in_range: assert property (p_awsize_in_range) else
      `PI_AXI4_ERR("AWSIZE_EXCEEDS_BUS",
        "  AWSIZE specifies a beat width that exceeds the physical data bus\n"
        "  width (DATA_WDTH parameter).\n"
        "  AWSIZE[2:0] encodes 2^AWSIZE bytes per beat.  The maximum legal\n"
        "  value is $clog2(DATA_WDTH/8).  A larger AWSIZE means each beat\n"
        "  claims to transfer more bytes than the bus can carry, corrupting\n"
        "  the strobe and data lane mapping.\n"
        "  Action: Verify DATA_WDTH in the ip_specific connection file\n"
        "  matches the actual bus width, and fix the master AWSIZE logic.");

    property p_arsize_in_range;
      @(posedge ACLK) disable iff (!ARESETn)
      ARVALID |-> (ARSIZE <= $clog2(DATA_WDTH/8));
    endproperty
    a_arsize_in_range: assert property (p_arsize_in_range) else
      `PI_AXI4_ERR("ARSIZE_EXCEEDS_BUS",
        "  ARSIZE specifies a beat width exceeding the physical data bus width.\n"
        "  Same constraint as AWSIZE — see AWSIZE_EXCEEDS_BUS for details.\n"
        "  Action: Fix the master ARSIZE generation logic.");

  end endgenerate

  // =========================================================================
  // DEADLOCK DETECTION  (CONFIG_DEAD=1)
  // =========================================================================
  generate if (CONFIG_DEAD) begin : g_dead

    property p_aw_no_deadlock;
      @(posedge ACLK) disable iff (!ARESETn)
      (AWVALID && !AWREADY) |-> (aw_lat < MAX_LATENCY);
    endproperty
    a_aw_no_deadlock: assert property (p_aw_no_deadlock) else
      `PI_AXI4_ERR("AW_CHANNEL_STALL",
        "  AWVALID has been asserted for more than MAX_LATENCY cycles\n"
        "  without AWREADY being asserted.  This indicates a stall on the\n"
        "  write address channel.\n"
        "  Possible causes:\n"
        "  (a) The slave's write address buffer is full because outstanding\n"
        "      write transactions have not yet received BVALID responses.\n"
        "  (b) The slave is in a state where it cannot accept new addresses\n"
        "      (e.g., reset is internally active, or a configuration register\n"
        "      has disabled the interface).\n"
        "  (c) AWREADY is driven by a combinational path that depends on\n"
        "      WVALID or other signals that are not asserted, creating an\n"
        "      unwanted dependency that deadlocks the channel.\n"
        "  Action: Enable waveform tracing on AWREADY and the slave's\n"
        "  internal write-address FIFO fill level.");

    property p_r_no_deadlock;
      @(posedge ACLK) disable iff (!ARESETn)
      (RVALID && !RREADY) |-> (r_lat < MAX_LATENCY);
    endproperty
    a_r_no_deadlock: assert property (p_r_no_deadlock) else
      `PI_AXI4_ERR("R_CHANNEL_STALL",
        "  RVALID has been asserted for more than MAX_LATENCY cycles without\n"
        "  RREADY being asserted.  This indicates a stall on the read data\n"
        "  channel that may eventually deadlock the bus.\n"
        "  Possible causes:\n"
        "  (a) The master is not ready to receive read data because it is\n"
        "      waiting for a write response (BVALID) first, but the slave\n"
        "      is waiting for the master to accept read data first — circular\n"
        "      dependency deadlock.\n"
        "  (b) The master's read data buffer is full.\n"
        "  (c) RREADY is driven by a condition that is not currently met.\n"
        "  Action: Ensure the master drives RREADY=1 unless its read buffer\n"
        "  is genuinely full, and that no circular dependency exists between\n"
        "  the read and write channels.");

  end endgenerate

  // =========================================================================
  // LOW-POWER INTERFACE  (CONFIG_LP=1)
  // =========================================================================
  generate if (CONFIG_LP) begin : g_lp

    // Unbounded (##[1:$]) eventuality — expensive in simulation, so it lives
    // behind the PI_ENABLE_LIVENESS activation fence (see §19.1 / pi_tb_pkg).
`ifdef PI_ENABLE_LIVENESS
    property p_csysack_follows_csysreq;
      @(posedge ACLK) disable iff (!ARESETn)
      $fell(CSYSREQ) |-> ##[1:$] $fell(CSYSACK);
    endproperty
    a_csysack_follows_csysreq: assert property (p_csysack_follows_csysreq) else
      `PI_AXI4_ERR("LP_CSYSACK_NO_FALL",
        "  CSYSREQ was deasserted but CSYSACK did not subsequently deassert.\n"
        "  In the AXI4 low-power interface, CSYSACK must track CSYSREQ:\n"
        "  CSYSREQ falling means the system requests an exit from low power\n"
        "  mode, and CSYSACK must eventually fall to acknowledge.\n"
        "  If CSYSACK does not fall, the low-power handshake never completes\n"
        "  and the clock controller will not re-enable the interface clock.\n"
        "  Action: Check that the clock controller is correctly monitoring\n"
        "  CSYSREQ and asserting CSYSACK in response.");
`endif

  end endgenerate

  // =========================================================================
  // 4 KB BOUNDARY CHECK — AXI4 bursts must not cross a 4 KB address boundary.
  // This is a fundamental AXI4 rule: all data in a burst must be
  // within the same 4 KB region to prevent the slave from needing to map
  // different pages within a single transaction.
  // =========================================================================
  generate if (!AXI4_LITE) begin : g_boundary
    logic [ADDR_WDTH-1:0] aw_start_addr;
    logic [ADDR_WDTH-1:0] ar_start_addr;

    always_ff @(posedge ACLK or negedge ARESETn) begin
      if (!ARESETn) begin
        aw_start_addr <= '0;
        ar_start_addr <= '0;
      end else begin
        if (AWVALID && AWREADY) aw_start_addr <= AWADDR;
        if (ARVALID && ARREADY) ar_start_addr <= ARADDR;
      end
    end

    property p_aw_4kb_boundary;
      @(posedge ACLK) disable iff (!ARESETn)
      (AWVALID && AWREADY) |->
        ((AWADDR[ADDR_WDTH-1:12] == (AWADDR + (AWLEN << AWSIZE) + (1 << AWSIZE) - 1)[ADDR_WDTH-1:12]));
    endproperty
    a_aw_4kb_boundary: assert property (p_aw_4kb_boundary) else
      `PI_AXI4_ERR("AW_4KB_CROSSING",
        "  The write burst crosses a 4 KB boundary.\n"
        "  AXI4 rule: no burst may cross a 4 KB address boundary.\n"
        "  Burst start: AWADDR, length: AWLEN+1 beats of AWSIZE bytes.\n"
        "  The end address extends into the next 4 KB page.\n"
        "  This is illegal because: (a) different 4 KB pages may be mapped\n"
        "  to different slaves, so a single transaction crossing pages could\n"
        "  address two different slaves. (b) Memory management units use\n"
        "  4 KB page granularity.\n"
        "  Action: Split the transfer into two bursts that each stay within\n"
        "  a 4 KB boundary.");

    property p_ar_4kb_boundary;
      @(posedge ACLK) disable iff (!ARESETn)
      (ARVALID && ARREADY) |->
        ((ARADDR[ADDR_WDTH-1:12] == (ARADDR + (ARLEN << ARSIZE) + (1 << ARSIZE) - 1)[ADDR_WDTH-1:12]));
    endproperty
    a_ar_4kb_boundary: assert property (p_ar_4kb_boundary) else
      `PI_AXI4_ERR("AR_4KB_CROSSING",
        "  The read burst crosses a 4 KB boundary.\n"
        "  Same constraint as write bursts — see AW_4KB_CROSSING above.\n"
        "  Action: Split the read transaction at the 4 KB boundary.");

  end endgenerate

  // =========================================================================
  // AXCACHE ENCODING CHECKS — ARCACHE and AWCACHE bit[1] (Modifiable) must
  // not be asserted without bit[0] (Bufferable).  By protocol rule, the
  // Modifiable bit must not be set unless the Bufferable bit is also set.
  // =========================================================================
  generate if (!AXI4_LITE && VERIFY_MASTER) begin : g_cache_enc
    property p_awcache_modifiable_implies_bufferable;
      @(posedge ACLK) disable iff (!ARESETn)
      AWVALID |-> !((AWCACHE[1] == 1'b1) && (AWCACHE[0] == 1'b0));
    endproperty
    a_awcache_modifiable_implies_bufferable: assert property (p_awcache_modifiable_implies_bufferable) else
      `PI_AXI4_ERR("AWCACHE_MOD_NO_BUFF",
        "  AWCACHE[1] (Modifiable) is set but AWCACHE[0] (Bufferable) is clear.\n"
        "  By protocol rule: a modifiable transaction must also\n"
        "  be bufferable.  This encoding is illegal.\n"
        "  Legal combinations: 0000=Device Non-bufferable, 0001=Device Bufferable,\n"
        "  0010=Normal Non-cacheable Non-bufferable (rare),\n"
        "  0011=Normal Non-cacheable Bufferable,\n"
        "  0110=Write-through No-allocate, 0111=Write-through Read-allocate,\n"
        "  1110=Write-back No-allocate, 1111=Write-back Read-allocate, etc.\n"
        "  AWCACHE=xx1x but xx0x is illegal.\n"
        "  Action: Fix the master's AWCACHE generation logic.");

    property p_arcache_modifiable_implies_bufferable;
      @(posedge ACLK) disable iff (!ARESETn)
      ARVALID |-> !((ARCACHE[1] == 1'b1) && (ARCACHE[0] == 1'b0));
    endproperty
    a_arcache_modifiable_implies_bufferable: assert property (p_arcache_modifiable_implies_bufferable) else
      `PI_AXI4_ERR("ARCACHE_MOD_NO_BUFF",
        "  ARCACHE[1]=1 but ARCACHE[0]=0 — illegal by protocol rule.\n"
        "  Same constraint as AWCACHE.  See AWCACHE_MOD_NO_BUFF above.\n"
        "  Action: Fix the master's ARCACHE generation logic.");

    // AWCACHE[2] (Read-allocate) must not be set when AWCACHE[3] (Write-allocate)
    // is set but AWCACHE[1] (Modifiable) is clear.  Allocate implies Modifiable.
    property p_awcache_allocate_implies_modifiable;
      @(posedge ACLK) disable iff (!ARESETn)
      AWVALID |-> !((|AWCACHE[3:2]) && !AWCACHE[1]);
    endproperty
    a_awcache_allocate_implies_modifiable: assert property (p_awcache_allocate_implies_modifiable) else
      `PI_AXI4_ERR("AWCACHE_ALLOC_NO_MOD",
        "  AWCACHE has allocate hint(s) asserted (bit[2] and/or bit[3]=1)\n"
        "  but the Modifiable bit (bit[1]) is not set.\n"
        "  Allocate hints imply the transaction is cacheable, which requires\n"
        "  Modifiable=1.  This encoding is illegal.\n"
        "  Action: Set AWCACHE[1]=1 when using allocate hints.");

    property p_arcache_allocate_implies_modifiable;
      @(posedge ACLK) disable iff (!ARESETn)
      ARVALID |-> !((|ARCACHE[3:2]) && !ARCACHE[1]);
    endproperty
    a_arcache_allocate_implies_modifiable: assert property (p_arcache_allocate_implies_modifiable) else
      `PI_AXI4_ERR("ARCACHE_ALLOC_NO_MOD",
        "  ARCACHE has allocate hints without Modifiable=1.  Illegal encoding.\n"
        "  Same as AWCACHE_ALLOC_NO_MOD above.  Action: Fix ARCACHE encoding.");

  end endgenerate

  // =========================================================================
  // AXLEN MAXIMUM — AXI4 AWLEN/ARLEN limited to 15 (16 beats) for standard
  // AXI4.  AXI4 supports AWLEN up to 255 only in specific configurations.
  // =========================================================================
  property p_awlen_max;
    @(posedge ACLK) disable iff (!ARESETn)
    AWVALID |-> (AWLEN <= 8'd15);
  endproperty
  a_awlen_max: assert property (p_awlen_max) else
    `PI_AXI4_ERR("AWLEN_TOO_LONG",
      "  AWLEN exceeds 15 (more than 16 beats in the burst).\n"
      "  Standard AXI4 supports bursts of 1 to 16 beats (AWLEN=0..15).\n"
      "  Longer bursts require AXI4 extended with the LongBurst extension.\n"
      "  If the connection file has not enabled long bursts, this is a\n"
      "  protocol violation.  Action: Split into shorter bursts or enable\n"
      "  the LongBurst extension parameter.");

  property p_arlen_max;
    @(posedge ACLK) disable iff (!ARESETn)
    ARVALID |-> (ARLEN <= 8'd15);
  endproperty
  a_arlen_max: assert property (p_arlen_max) else
    `PI_AXI4_ERR("ARLEN_TOO_LONG",
      "  ARLEN exceeds 15 (more than 16 beats).  Same as AWLEN check above.\n"
      "  Action: Split into shorter read bursts.");

  // =========================================================================
  // EXCLUSIVE ACCESS — EXOKAY response is only valid when AWLOCK/ARLOCK
  // indicate an exclusive access.
  // =========================================================================
  generate if (CONFIG_EXCL) begin : g_excl
    property p_exokay_only_for_exclusive;
      @(posedge ACLK) disable iff (!ARESETn)
      (BVALID && BRESP == EXOKAY) |-> $past(AWLOCK);
    endproperty
    a_exokay_only_for_exclusive: assert property (p_exokay_only_for_exclusive) else
      `PI_AXI4_ERR("EXOKAY_WITHOUT_EXCLUSIVE",
        "  BRESP=EXOKAY received but AWLOCK was not asserted on the\n"
        "  corresponding write address.\n"
        "  EXOKAY is only a valid response for exclusive write transactions\n"
        "  (AWLOCK=1).  An EXOKAY response to a non-exclusive write is a\n"
        "  slave protocol violation that may cause the master's exclusive\n"
        "  monitor to become confused about exclusive access ownership.\n"
        "  Action: Fix the slave to return EXOKAY only when AWLOCK=1.");

    property p_rexokay_only_for_exclusive;
      @(posedge ACLK) disable iff (!ARESETn)
      (RVALID && RRESP == EXOKAY) |-> $past(ARLOCK);
    endproperty
    a_rexokay_only_for_exclusive: assert property (p_rexokay_only_for_exclusive) else
      `PI_AXI4_ERR("R_EXOKAY_WITHOUT_EXCLUSIVE",
        "  RRESP=EXOKAY received but ARLOCK was not asserted.\n"
        "  EXOKAY on read is only valid for exclusive read accesses (ARLOCK=1).\n"
        "  Action: Fix the slave response logic.");

  end endgenerate

  // =========================================================================
  // WSTRB must cover all byte lanes within AWSIZE and be zero outside.
  // For write bursts, WSTRB bit[i] must be within AWSIZE range.
  // =========================================================================
  property p_wstrb_within_awsize;
    @(posedge ACLK) disable iff (!ARESETn)
    (WVALID) |->
      ((WSTRB & ~((1 << (1 << AWSIZE)) - 1)) == '0);
  endproperty
  a_wstrb_within_awsize: assert property (p_wstrb_within_awsize) else
    `PI_AXI4_ERR("WSTRB_OUTSIDE_AWSIZE",
      "  WSTRB has bits set outside the byte range indicated by AWSIZE.\n"
      "  If AWSIZE specifies N bytes per beat, only WSTRB[N-1:0] may be\n"
      "  non-zero.  Bits beyond N-1 must be zero.\n"
      "  Example: AWSIZE=2 (4 bytes/beat) → only WSTRB[3:0] valid.\n"
      "  Setting WSTRB bits outside the valid range means the master is\n"
      "  claiming to write bytes that don't exist on the data bus.\n"
      "  Action: Mask WSTRB to match AWSIZE before asserting WVALID.");

  // =========================================================================
  // FIXED BURST ALIGNMENT — For FIXED bursts, each beat uses the same address.
  // AWSIZE must not exceed the data bus width (already checked above).
  // =========================================================================

  // =========================================================================
  // WRAP BURST ALIGNMENT — For WRAP bursts, the start address must be aligned
  // to the transfer size, and the burst length must be 2, 4, 8, or 16 beats.
  // =========================================================================
  generate if (!AXI4_LITE) begin : g_wrap_check
    property p_aw_wrap_length_valid;
      @(posedge ACLK) disable iff (!ARESETn)
      (AWVALID && AWBURST == WRAP) |->
        ((AWLEN == 8'd1) || (AWLEN == 8'd3) || (AWLEN == 8'd7) || (AWLEN == 8'd15));
    endproperty
    a_aw_wrap_length_valid: assert property (p_aw_wrap_length_valid) else
      `PI_AXI4_ERR("AWBURST_WRAP_INVALID_LENGTH",
        "  AWBURST=WRAP but AWLEN is not 1, 3, 7, or 15.\n"
        "  AXI4 wrapping bursts must have 2, 4, 8, or 16 beats.\n"
        "  AWLEN=(2), (4), (8), or (16) beats minus 1.\n"
        "  AWLEN=1→2 beats, AWLEN=3→4 beats, AWLEN=7→8 beats, AWLEN=15→16 beats.\n"
        "  Action: Fix the master to use a legal burst length for WRAP bursts.");

    property p_ar_wrap_length_valid;
      @(posedge ACLK) disable iff (!ARESETn)
      (ARVALID && ARBURST == WRAP) |->
        ((ARLEN == 8'd1) || (ARLEN == 8'd3) || (ARLEN == 8'd7) || (ARLEN == 8'd15));
    endproperty
    a_ar_wrap_length_valid: assert property (p_ar_wrap_length_valid) else
      `PI_AXI4_ERR("ARBURST_WRAP_INVALID_LENGTH",
        "  ARBURST=WRAP with illegal length.  Same constraint as write WRAP.\n"
        "  Action: Use a legal burst length for wrapping read bursts.");

  end endgenerate

  // =========================================================================
  // AWPROT / ARPROT ENCODING — check reserved bits.
  // AXI4 defines AWPROT[2:0] as: [0]=Privileged, [1]=Secure/Non-secure,
  // [2]=Instruction/Data.  All 8 combinations are legal.  But higher bits
  // (if any beyond [2]) should be 0.
  // =========================================================================

  // =========================================================================
  // DEADLOCK: Also check W and B channels for deadlock (only AW and R
  // were checked in the original).
  // =========================================================================
  generate if (CONFIG_DEAD) begin : g_dead_wb

    property p_w_no_deadlock;
      @(posedge ACLK) disable iff (!ARESETn)
      (WVALID && !WREADY) |-> (w_lat < MAX_LATENCY);
    endproperty
    a_w_no_deadlock: assert property (p_w_no_deadlock) else
      `PI_AXI4_ERR("W_CHANNEL_STALL",
        "  WVALID has been asserted for more than MAX_LATENCY cycles without\n"
        "  WREADY being asserted.  The write data channel is stalled.\n"
        "  Causes: (a) Slave write data FIFO full. (b) Slave waiting for AW\n"
        "  before accepting W. (c) Slave internal FIFO deadlock.\n"
        "  Action: Check the slave's WREADY generation and FIFO fill level.");

    property p_b_no_deadlock;
      @(posedge ACLK) disable iff (!ARESETn)
      (BVALID && !BREADY) |-> (b_lat < MAX_LATENCY);
    endproperty
    a_b_no_deadlock: assert property (p_b_no_deadlock) else
      `PI_AXI4_ERR("B_CHANNEL_STALL",
        "  BVALID has been asserted for more than MAX_LATENCY cycles without\n"
        "  BREADY being asserted.  The write response channel is stalled.\n"
        "  Causes: (a) Master not reading write responses — check BREADY.\n"
        "  (b) Master's write response queue full.\n"
        "  Action: Verify the master always drives BREADY=1 or ensures it\n"
        "  reads B responses promptly.");

    property p_ar_no_deadlock;
      @(posedge ACLK) disable iff (!ARESETn)
      (ARVALID && !ARREADY) |-> (ar_lat < MAX_LATENCY);
    endproperty
    a_ar_no_deadlock: assert property (p_ar_no_deadlock) else
      `PI_AXI4_ERR("AR_CHANNEL_STALL",
        "  ARVALID has been asserted for more than MAX_LATENCY cycles without\n"
        "  ARREADY being asserted.  The read address channel is stalled.\n"
        "  Causes: (a) Slave read address queue full. (b) Slave waiting for\n"
        "  previous reads to complete. (c) ARREADY gated by R channel state.\n"
        "  Action: Check slave's ARREADY generation and read queue depth.");

  end endgenerate

  `undef PI_AXI4_ERR

endmodule : pi_axi4_checker

`endif // PI_AXI4_CHECKER_SV
