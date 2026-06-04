// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 thcoura
// pi_axi4s_checker.sv — AXI4-Stream Protocol Checker
//
// Original SystemVerilog assertions for the AXI4-Stream protocol.
// Checks TVALID/TREADY handshake stability, TDATA validity, TLAST packet
// boundary consistency, TKEEP/TSTRB byte qualifier rules, and X-propagation.

`ifndef PI_AXI4S_CHECKER_SV
`define PI_AXI4S_CHECKER_SV

import pi_tb_pkg::*;

module pi_axi4s_checker #(
  parameter string BUS_INSTANCE    = "AXI4S_DEFAULT",
  parameter int    VERIFY_MASTER   = 1,
  parameter int    VERIFY_SLAVE    = 1,
  parameter int    DATA_WDTH_BYTES = 8,     // data bus width in bytes
  parameter int    ID_WDTH         = 4,
  parameter int    DEST_WDTH       = 4,
  parameter int    USER_WDTH       = 16,
  parameter int    CONFIG_XPROP    = 1,
  parameter int    CONFIG_RCMND    = 1,
  parameter int    MAXWAITS        = 16     // max cycles TVALID held without TREADY
)(
  input logic                           ACLK,
  input logic                           ARESETn,
  input logic                           TVALID,
  input logic                           TREADY,
  input logic [DATA_WDTH_BYTES*8-1:0]   TDATA,
  input logic [DATA_WDTH_BYTES-1:0]     TSTRB,  // byte qualifier: data/position
  input logic [DATA_WDTH_BYTES-1:0]     TKEEP,  // byte qualifier: data/null
  input logic                           TLAST,  // end of packet
  input logic [ID_WDTH-1:0]             TID,
  input logic [DEST_WDTH-1:0]           TDEST,
  input logic [USER_WDTH-1:0]           TUSER
);

  `define PI_AXI4S_ERR(CHK, MSG) \
    begin \
      $error("[PI AXI4S CHECKER][%0t][%s] RULE VIOLATION: %s\n%s", \
             $time, BUS_INSTANCE, CHK, MSG); \
      pi_tb_pkg::sv_err_count++; \
    end

  int unsigned tvalid_hold_ctr;

  always_ff @(posedge ACLK or negedge ARESETn) begin
    if (!ARESETn) tvalid_hold_ctr <= 0;
    else if (TVALID && !TREADY) tvalid_hold_ctr <= tvalid_hold_ctr + 1;
    else                        tvalid_hold_ctr <= 0;
  end

  // =========================================================================
  // TVALID must not deassert without TREADY (handshake stability)
  // =========================================================================
  property p_tvalid_stable;
    @(posedge ACLK) disable iff (!ARESETn)
    (TVALID && !TREADY) |=> TVALID;
  endproperty
  a_tvalid_stable: assert property (p_tvalid_stable) else
    `PI_AXI4S_ERR("TVALID_DEASSERTED_WITHOUT_TREADY",
      "  TVALID deasserted before TREADY was asserted.  The AXI4-Stream\n"
      "  protocol requires that once the master asserts TVALID, it must\n"
      "  hold it high until the slave asserts TREADY to complete the\n"
      "  handshake.  Premature deassertion of TVALID loses the current\n"
      "  data beat, breaking the packet boundary that TLAST establishes.\n"
      "  This will cause the slave to receive an incomplete packet.\n"
      "  Action: Latch TVALID once asserted; clear it only after TREADY=1.");

  // =========================================================================
  // TVALID during reset must be 0
  // =========================================================================
  property p_tvalid_reset;
    @(posedge ACLK)
    !ARESETn |-> !TVALID;
  endproperty
  a_tvalid_reset: assert property (p_tvalid_reset) else
    `PI_AXI4S_ERR("TVALID_DURING_RESET",
      "  TVALID is asserted while ARESETn=0.\n"
      "  The master must deassert TVALID during reset.  An asserted TVALID\n"
      "  during reset may cause the slave to accept spurious data beats\n"
      "  before its internal FIFOs and packet counters have been cleared.\n"
      "  Action: Gate TVALID through ARESETn in the master output logic.");

  // =========================================================================
  // X-PROPAGATION
  // =========================================================================
  generate if (CONFIG_XPROP) begin : g_xprop

    property p_tvalid_no_x;
      @(posedge ACLK) disable iff (!ARESETn)
      !$isunknown(TVALID);
    endproperty
    a_tvalid_no_x: assert property (p_tvalid_no_x) else
      `PI_AXI4S_ERR("TVALID_X",
        "  TVALID contains X or Z.\n"
        "  The slave samples TVALID on every clock to detect new data beats.\n"
        "  X/Z on TVALID prevents the slave from knowing whether a beat is\n"
        "  present, which will corrupt packet flow and byte accounting.\n"
        "  Action: Ensure TVALID is driven from a properly reset register.");

    property p_tdata_no_x_when_valid;
      @(posedge ACLK) disable iff (!ARESETn)
      (TVALID && TKEEP != '0) |-> !$isunknown(TDATA);
    endproperty
    a_tdata_no_x_when_valid: assert property (p_tdata_no_x_when_valid) else
      `PI_AXI4S_ERR("TDATA_X_WHEN_VALID",
        "  TDATA contains X or Z on a byte lane that TKEEP marks as valid\n"
        "  (TKEEP bit=1 means the byte lane carries meaningful payload).\n"
        "  The slave uses TDATA directly as payload data.  X/Z byte lanes\n"
        "  that the slave treats as valid will corrupt the received packet.\n"
        "  Action: Ensure the master drives valid data on all byte lanes\n"
        "  that correspond to TKEEP=1 bits before asserting TVALID.");

    property p_tlast_no_x_when_valid;
      @(posedge ACLK) disable iff (!ARESETn)
      TVALID |-> !$isunknown(TLAST);
    endproperty
    a_tlast_no_x_when_valid: assert property (p_tlast_no_x_when_valid) else
      `PI_AXI4S_ERR("TLAST_X_WHEN_VALID",
        "  TLAST contains X or Z while TVALID is asserted.\n"
        "  TLAST marks the end of a packet.  If TLAST is unknown, the slave\n"
        "  cannot determine whether this is the final beat, causing it to\n"
        "  accumulate or release the packet at the wrong time, corrupting\n"
        "  packet framing for all subsequent packets.\n"
        "  Action: Drive TLAST from a beat counter based on the packet length\n"
        "  known at the start of transmission.");

    property p_tkeep_no_x_when_valid;
      @(posedge ACLK) disable iff (!ARESETn)
      TVALID |-> !$isunknown(TKEEP);
    endproperty
    a_tkeep_no_x_when_valid: assert property (p_tkeep_no_x_when_valid) else
      `PI_AXI4S_ERR("TKEEP_X_WHEN_VALID",
        "  TKEEP contains X or Z while TVALID is asserted.\n"
        "  TKEEP identifies which byte lanes carry valid payload data.\n"
        "  X/Z means the slave cannot determine which bytes to keep and\n"
        "  which to discard, corrupting the effective packet length.\n"
        "  Action: Drive TKEEP from the same source as the packet length\n"
        "  metadata, ensuring it is valid before TVALID is asserted.");

    property p_tstrb_no_x;
      @(posedge ACLK) disable iff (!ARESETn)
      TVALID |-> !$isunknown(TSTRB);
    endproperty
    a_tstrb_no_x: assert property (p_tstrb_no_x) else
      `PI_AXI4S_ERR("TSTRB_X",
        "  TSTRB contains X or Z while TVALID is asserted.\n"
        "  TSTRB identifies position bytes vs data bytes in TDATA.\n"
        "  An unknown TSTRB means the receiver cannot determine the packet\n"
        "  structure, producing corrupted output data.\n"
        "  Action: Drive TSTRB from a reset register or a constant.");

    property p_tready_no_x;
      @(posedge ACLK) disable iff (!ARESETn)
      !$isunknown(TREADY);
    endproperty
    a_tready_no_x: assert property (p_tready_no_x) else
      `PI_AXI4S_ERR("TREADY_X",
        "  TREADY contains X or Z.\n"
        "  The master samples TREADY to decide whether the slave accepted the\n"
        "  current beat.  X/Z on TREADY causes the master to be unable to\n"
        "  determine whether the handshake completed, which may cause it to\n"
        "  either re-send the same beat (duplication) or skip a beat (loss).\n"
        "  Action: Drive TREADY from a properly reset slave register.");

  end endgenerate

  // =========================================================================
  // TKEEP / TSTRB consistency rule:
  // If TSTRB[i]=1 (data byte) then TKEEP[i] must also be 1.
  // TKEEP[i]=0 means byte is null — TSTRB[i] must then also be 0.
  // =========================================================================
  property p_tstrb_implies_tkeep;
    @(posedge ACLK) disable iff (!ARESETn)
    TVALID |-> ((TSTRB & ~TKEEP) == '0);
  endproperty
  a_tstrb_implies_tkeep: assert property (p_tstrb_implies_tkeep) else
    `PI_AXI4S_ERR("TSTRB_WITHOUT_TKEEP",
      "  TSTRB has a bit set (=1) where the corresponding TKEEP bit is 0\n"
      "  (null byte).  This is illegal by protocol rule.\n"
      "  TSTRB[i]=1 indicates a data byte (not a position byte) which\n"
      "  requires TKEEP[i]=1 (the byte lane carries valid data).  Asserting\n"
      "  TSTRB without the corresponding TKEEP means the master claims the\n"
      "  lane contains data while simultaneously marking it as null,\n"
      "  an incoherent state that causes undefined slave behaviour.\n"
      "  Action: Fix the TSTRB generation to be a subset of TKEEP at all times.\n"
      "  Specifically: TSTRB = TSTRB & TKEEP must hold as an invariant.");

  // =========================================================================
  // TLAST rules:
  // After TLAST=1 is transferred (TVALID=TREADY=TLAST=1), TVALID must
  // deassert for at least one cycle before the next packet begins
  // (recommended, not strictly required, but important for receivers that
  // use the TLAST→TVALID gap to process the completed packet).
  // =========================================================================
  generate if (CONFIG_RCMND) begin : g_tlast_gap

    property p_tlast_gap;
      @(posedge ACLK) disable iff (!ARESETn)
      (TVALID && TREADY && TLAST) |=> !TVALID;
    endproperty
    a_tlast_gap: assert property (p_tlast_gap) else
      `PI_AXI4S_ERR("NO_IDLE_AFTER_TLAST",
        "  TVALID remained asserted immediately after packet completion\n"
        "  (TVALID=TREADY=TLAST=1).  Recommended practice is to deassert\n"
        "  TVALID for at least one cycle after TLAST to give the receiver\n"
        "  time to process the completed packet before the next one begins.\n"
        "  Violation of this recommendation can cause back-to-back packet\n"
        "  merging in receivers that use the inter-packet gap for framing.\n"
        "  Action: Insert at least one IDLE cycle between packets by\n"
        "  deasserting TVALID for one clock after each TLAST handshake.");

  end endgenerate

  // =========================================================================
  // TREADY backpressure limit
  // =========================================================================
  generate if (MAXWAITS > 0) begin : g_backpressure

    property p_tready_not_too_late;
      @(posedge ACLK) disable iff (!ARESETn)
      TVALID |-> (tvalid_hold_ctr < MAXWAITS);
    endproperty
    a_tready_not_too_late: assert property (p_tready_not_too_late) else
      `PI_AXI4S_ERR("TREADY_BACKPRESSURE_EXCEEDED",
        "  TVALID has been asserted for more than MAXWAITS clock cycles\n"
        "  without TREADY being asserted.  This indicates excessive\n"
        "  backpressure from the slave receiver.\n"
        "  Excessive backpressure can cause the master-side FIFO to fill\n"
        "  up and lose data, and may indicate a slave-side stall or hang.\n"
        "  Possible causes:\n"
        "  (a) The slave receiver FIFO is full because downstream processing\n"
        "      is not consuming data fast enough.\n"
        "  (b) The slave is in an error recovery state and has paused TREADY.\n"
        "  (c) The slave requires a flow-control mechanism (e.g., a credit-\n"
        "      based protocol) that is not being applied.\n"
        "  Action: Investigate the slave's TREADY generation logic.  Increase\n"
        "  MAXWAITS in the checker parameters only if the backpressure is\n"
        "  by design and the master FIFO has sufficient depth.");

  end endgenerate

  // =========================================================================
  // TDATA STABILITY — TDATA must be stable while TVALID=1 and TREADY=0.
  // The master must not change the data while waiting for handshake.
  // =========================================================================
  property p_tdata_stable;
    @(posedge ACLK) disable iff (!ARESETn)
    (TVALID && !TREADY) |=> $stable(TDATA);
  endproperty
  a_tdata_stable: assert property (p_tdata_stable) else
    `PI_AXI4S_ERR("TDATA_UNSTABLE",
      "  TDATA changed while TVALID=1 and TREADY=0.\n"
      "  The AXI4-Stream protocol requires TDATA to remain stable once\n"
      "  TVALID is asserted until the handshake completes (TREADY=1).\n"
      "  Changing TDATA mid-handshake corrupts the current beat because\n"
      "  the slave may sample it at any point while TVALID=1.\n"
      "  Action: Latch TDATA before asserting TVALID; hold stable until\n"
      "  after the TVALID&TREADY handshake completes.");

  // =========================================================================
  // TKEEP CONTIGUITY — In each beat, TKEEP must not have gaps between
  // valid bytes.  All 1s must be contiguous starting from bit 0.
  // This means TKEEP patterns like 8'b00001111 are legal, but
  // 8'b01001111 (gap at bit 4) or 8'b00001001 (gap at bit 0) are illegal.
  // =========================================================================
  generate if (CONFIG_RCMND) begin : g_tkeep_contig
    logic [DATA_WDTH_BYTES-1:0] tkeep_masked;
    // Check: for each bit i where TKEEP[i]=1, all bits j < i must also be 1
    // Equivalent check: ~TKEEP must be of the form {1{...}, 0{...}} from MSB downward
    // Simpler: after the first 0 in TKEEP (from LSB), all higher bits must be 0
    // This is: TKEEP must be of the form {N{1'b0}, M{1'b1}} from MSB to LSB, N+M=DATA_WDTH_BYTES
    // Equivalent: (TKEEP & (TKEEP+1)) == 0 when TKEEP != 0 (no gaps)

    property p_tkeep_contiguous;
      @(posedge ACLK) disable iff (!ARESETn)
      (TVALID && TKEEP != '0) |->
        ((TKEEP & (TKEEP + 1'b1)) == '0);
    endproperty
    a_tkeep_contiguous: assert property (p_tkeep_contiguous) else
      `PI_AXI4S_ERR("TKEEP_NOT_CONTIGUOUS",
        "  TKEEP byte qualifier has non-contiguous valid bytes (a gap).\n"
        "  The AXI4-Stream protocol requires that null bytes (TKEEP=0)\n"
        "  can only appear at the end of a beat, after all valid bytes.\n"
        "  Examples: 8'b00001111 is legal (4 valid, 4 null at MSB end).\n"
        "  8'b00001110 is ILLEGAL (null byte at bit 0, then valid at bit 1).\n"
        "  8'b10101010 is ILLEGAL (gaps between valid bytes).\n"
        "  Action: Ensure that when position bytes or sparse data are needed,\n"
        "  TSTRB is used to mark position bytes and TKEEP marks contiguous\n"
        "  data from bit 0 upward.");

  end endgenerate

  // =========================================================================
  // TID / TDEST / TUSER STABILITY — These sideband signals must remain
  // stable for the entire duration of a packet (from first beat after
  // reset/gap to TLAST handshake).  Per recommended practice.
  // =========================================================================
  generate if (CONFIG_RCMND) begin : g_sband_stable

    logic [ID_WDTH-1:0]   packet_tid;
    logic [DEST_WDTH-1:0] packet_tdest;
    logic [USER_WDTH-1:0] packet_tuser;
    logic                  in_packet;

    always_ff @(posedge ACLK or negedge ARESETn) begin
      if (!ARESETn) begin
        in_packet <= 1'b0;
      end else begin
        if (TVALID && TREADY && TLAST) begin
          in_packet <= 1'b0;  // packet ended
        end
        if (TVALID && TREADY && !in_packet && !TLAST) begin
          // first beat of a new packet
          in_packet  <= 1'b1;
          packet_tid   <= TID;
          packet_tdest <= TDEST;
          packet_tuser <= TUSER;
        end
      end
    end

    property p_tid_stable_in_packet;
      @(posedge ACLK) disable iff (!ARESETn)
      (in_packet && TVALID && !TLAST) |-> (TID == packet_tid);
    endproperty
    a_tid_stable_in_packet: assert property (p_tid_stable_in_packet) else
      `PI_AXI4S_ERR("TID_CHANGED_IN_PACKET",
        "  TID changed value within a packet.\n"
        "  TID identifies the stream or data flow.  Changing it mid-packet\n"
        "  causes the slave's routing/demux logic to redirect the remaining\n"
        "  beats of the packet to a different destination, corrupting both\n"
        "  the current and the new destination's data.\n"
        "  Action: Hold TID stable for the entire packet duration.");

    property p_tdest_stable_in_packet;
      @(posedge ACLK) disable iff (!ARESETn)
      (in_packet && TVALID) |-> (TDEST == packet_tdest);
    endproperty
    a_tdest_stable_in_packet: assert property (p_tdest_stable_in_packet) else
      `PI_AXI4S_ERR("TDEST_CHANGED_IN_PACKET",
        "  TDEST changed value within a packet.\n"
        "  TDEST specifies the destination for this stream.  Changing it\n"
        "  mid-packet routes beats to different destinations, corrupting\n"
        "  the packet at both the old and new destinations.\n"
        "  Action: Hold TDEST stable for the entire packet duration.");

    property p_tuser_stable_in_packet;
      @(posedge ACLK) disable iff (!ARESETn)
      (in_packet && TVALID) |-> (TUSER == packet_tuser);
    endproperty
    a_tuser_stable_in_packet: assert property (p_tuser_stable_in_packet) else
      `PI_AXI4S_ERR("TUSER_CHANGED_IN_PACKET",
        "  TUSER changed value within a packet.\n"
        "  TUSER carries per-beat or per-packet user-defined sideband\n"
        "  information.  Changing it mid-packet is unusual and may indicate\n"
        "  unintended toggling.  If per-beat TUSER variation is intentional,\n"
        "  relax this check.  Action: Verify TUSER generation logic.");

  end endgenerate

  `undef PI_AXI4S_ERR

endmodule : pi_axi4s_checker

`endif // PI_AXI4S_CHECKER_SV
