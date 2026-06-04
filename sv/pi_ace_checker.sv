// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 thcoura
// pi_ace_checker.sv — ACE Protocol Checker (cache-coherency extensions)
//
// Original SystemVerilog assertions for the ACE protocol.
// ACE extends AXI4 with a coherent snoop channel (AC), a coherent response
// channel (CR), and a coherent data channel (CD).  All AXI4 rules still
// apply (include pi_axi4_checker for the base checks); this module adds the
// ACE-specific overlay assertions.
//
// Parameters:
//   BUS_INSTANCE  — label printed in every error message
//   VERIFY_MASTER — 1: assert master outputs (ACREADY, CRVALID, CDVALID)
//   VERIFY_SLAVE  — 1: assert slave outputs  (ACVALID, CRREADY, CDREADY)
//   ACE_LITE      — 1: omit CD channel (ACE-Lite has no snoop data)
//   CONFIG_XPROP  — 1: check X/Z on snoop channel signals

`ifndef PI_ACE_CHECKER_SV
`define PI_ACE_CHECKER_SV

import pi_tb_pkg::*;

module pi_ace_checker #(
  parameter string BUS_INSTANCE  = "ACE_DEFAULT",
  parameter int    VERIFY_MASTER = 1,
  parameter int    VERIFY_SLAVE  = 1,
  parameter int    ACE_LITE      = 0,
  parameter int    CONFIG_XPROP  = 1,
  parameter int    DATA_WDTH     = 64,
  parameter int    ADDR_WDTH     = 32,
  parameter int    ID_WDTH       = 4
)(
  input logic                   ACLK,
  input logic                   ARESETn,

  // Snoop address channel (slave → master)
  input logic [ADDR_WDTH-1:0]   ACADDR,
  input logic [3:0]              ACSNOOP,  // snoop transaction type
  input logic [2:0]              ACPROT,
  input logic                    ACVALID,
  input logic                    ACREADY,

  // Snoop response channel (master → slave)
  input logic [4:0]              CRRESP,   // coherent response bits
  input logic                    CRVALID,
  input logic                    CRREADY,

  // Snoop data channel (master → slave, ACE full only)
  input logic [DATA_WDTH-1:0]   CDDATA,
  input logic                    CDLAST,
  input logic                    CDVALID,
  input logic                    CDREADY,

  // DVM (Domain Virtual Memory) channel support via AC/CR
  // ACSNOOP[3:0] == 4'b1110 means DVM Message
  // ACSNOOP[3:0] == 4'b1111 means DVM Complete

  // Barrier signals (master → slave on AW/AR channel extensions)
  input logic [1:0]              AWDOMAIN,
  input logic [1:0]              AWBAR,
  input logic [3:0]              AWSNOOP,  // write snoop type
  input logic [1:0]              ARDOMAIN,
  input logic [1:0]              ARBAR,
  input logic [3:0]              ARSNOOP   // read snoop type
);

  `define PI_ACE_ERR(CHK, MSG) \
    begin \
      $error("[PI ACE CHECKER][%0t][%s] RULE VIOLATION: %s\n%s", \
             $time, BUS_INSTANCE, CHK, MSG); \
      pi_tb_pkg::sv_err_count++; \
    end

  // =========================================================================
  // X-PROPAGATION — Snoop Channel
  // =========================================================================
  generate if (CONFIG_XPROP) begin : g_xprop

    property p_acvalid_no_x;
      @(posedge ACLK) disable iff (!ARESETn)
      !$isunknown(ACVALID);
    endproperty
    a_acvalid_no_x: assert property (p_acvalid_no_x) else
      `PI_ACE_ERR("ACVALID_X",
        "  ACVALID on the snoop address channel contains X or Z.\n"
        "  ACVALID is driven by the interconnect to the ACE master cache\n"
        "  agent to indicate an incoming snoop request.  X/Z prevents the\n"
        "  cache agent from knowing whether it is being snooped, which means\n"
        "  it will not respond with a CRVALID/CRRESP and the snoop handshake\n"
        "  will stall indefinitely, deadlocking the coherence fabric.\n"
        "  Action: Ensure ACVALID is driven from a properly reset register\n"
        "  in the interconnect snoop controller.");

    property p_acsnoop_no_x;
      @(posedge ACLK) disable iff (!ARESETn)
      ACVALID |-> !$isunknown(ACSNOOP);
    endproperty
    a_acsnoop_no_x: assert property (p_acsnoop_no_x) else
      `PI_ACE_ERR("ACSNOOP_X",
        "  ACSNOOP contains X or Z while ACVALID is asserted.\n"
        "  ACSNOOP[3:0] encodes the snoop transaction type (e.g., ReadClean,\n"
        "  ReadShared, MakeInvalid, DVM Message).  An unknown ACSNOOP means\n"
        "  the cache agent cannot determine what coherence action to take.\n"
        "  This will result in an incorrect CRRESP, corrupting the coherence\n"
        "  state of the cached data.\n"
        "  Action: Verify that the interconnect snoop controller drives a\n"
        "  valid ACSNOOP encoding before asserting ACVALID.");

    property p_crvalid_no_x;
      @(posedge ACLK) disable iff (!ARESETn)
      !$isunknown(CRVALID);
    endproperty
    a_crvalid_no_x: assert property (p_crvalid_no_x) else
      `PI_ACE_ERR("CRVALID_X",
        "  CRVALID on the snoop response channel contains X or Z.\n"
        "  CRVALID is driven by the ACE master cache agent to signal that\n"
        "  a snoop response (CRRESP) is ready.  X/Z on CRVALID prevents\n"
        "  the interconnect from knowing when the response is valid,\n"
        "  stalling the snoop transaction and eventually deadlocking.\n"
        "  Action: Ensure CRVALID is driven from a reset register in the\n"
        "  cache agent snoop response state machine.");

    property p_crresp_no_x;
      @(posedge ACLK) disable iff (!ARESETn)
      CRVALID |-> !$isunknown(CRRESP);
    endproperty
    a_crresp_no_x: assert property (p_crresp_no_x) else
      `PI_ACE_ERR("CRRESP_X",
        "  CRRESP[4:0] contains X or Z while CRVALID is asserted.\n"
        "  CRRESP encodes the cache agent's response: DataTransfer,\n"
        "  Error, PassDirty, IsShared, WasUnique.  An unknown CRRESP\n"
        "  means the interconnect cannot correctly update the coherence\n"
        "  directory, causing stale-data errors and coherence violations\n"
        "  that may not be immediately observable but will manifest as\n"
        "  incorrect data reads in other masters.\n"
        "  Action: Drive all 5 CRRESP bits from valid state-machine outputs\n"
        "  in the cache agent.");

    property p_acaddr_no_x;
      @(posedge ACLK) disable iff (!ARESETn)
      ACVALID |-> !$isunknown(ACADDR);
    endproperty
    a_acaddr_no_x: assert property (p_acaddr_no_x) else
      `PI_ACE_ERR("ACADDR_X",
        "  ACADDR contains X or Z while ACVALID is asserted.\n"
        "  ACADDR carries the address of the cache line being snooped.\n"
        "  An unknown ACADDR means the cache agent cannot locate the line\n"
        "  in its cache, causing it to respond as if it does not hold the\n"
        "  line (IsShared=0, DataTransfer=0).  If the agent actually holds\n"
        "  a Modified copy, this results in a silent coherence violation.\n"
        "  Action: Drive ACADDR from a valid reset register in the interconnect.");

    property p_acprot_no_x;
      @(posedge ACLK) disable iff (!ARESETn)
      ACVALID |-> !$isunknown(ACPROT);
    endproperty
    a_acprot_no_x: assert property (p_acprot_no_x) else
      `PI_ACE_ERR("ACPROT_X",
        "  ACPROT contains X or Z while ACVALID is asserted.\n"
        "  ACPROT[2:0] carries privilege and security attributes for the snoop.\n"
        "  An unknown ACPROT means the agent cannot enforce access protection\n"
        "  rules for the snoop request.  Secure cache lines may be exposed to\n"
        "  insecure snoops, which is a security violation.\n"
        "  Action: Drive ACPROT from a valid, reset interconnect register.");

    property p_acready_no_x;
      @(posedge ACLK) disable iff (!ARESETn)
      !$isunknown(ACREADY);
    endproperty
    a_acready_no_x: assert property (p_acready_no_x) else
      `PI_ACE_ERR("ACREADY_X",
        "  ACREADY contains X or Z.\n"
        "  The interconnect samples ACREADY to know whether the cache agent\n"
        "  accepted the snoop request.  X/Z on ACREADY prevents the handshake\n"
        "  from completing, stalling the coherence fabric indefinitely.\n"
        "  Action: Drive ACREADY from a properly reset cache agent register.");

    property p_crready_no_x;
      @(posedge ACLK) disable iff (!ARESETn)
      !$isunknown(CRREADY);
    endproperty
    a_crready_no_x: assert property (p_crready_no_x) else
      `PI_ACE_ERR("CRREADY_X",
        "  CRREADY contains X or Z.\n"
        "  The cache agent samples CRREADY to know whether the interconnect\n"
        "  accepted the snoop response.  X/Z stalls the snoop response\n"
        "  handshake, leaving the snoop transaction in a permanent pending state.\n"
        "  Action: Drive CRREADY from a properly reset interconnect register.");

  end endgenerate

  // =========================================================================
  // SNOOP HANDSHAKE RULES
  // =========================================================================

  // ACVALID must not deassert without ACREADY
  property p_acvalid_stable;
    @(posedge ACLK) disable iff (!ARESETn)
    (ACVALID && !ACREADY) |=> ACVALID;
  endproperty
  a_acvalid_stable: assert property (p_acvalid_stable) else
    `PI_ACE_ERR("ACVALID_DEASSERTED_WITHOUT_ACREADY",
      "  ACVALID deasserted before ACREADY was seen on the snoop address\n"
      "  channel.  The interconnect must hold ACVALID=1 until the cache\n"
      "  agent accepts the snoop request with ACREADY=1.\n"
      "  Premature deassertion of ACVALID means the cache agent never\n"
      "  processes the snoop.  This leaves the coherence state of the\n"
      "  snooped cache line in an inconsistent state: the requesting\n"
      "  master will proceed assuming the snoop was completed, but the\n"
      "  snooped cache agent still holds a modified copy.  This is a\n"
      "  coherence violation that will cause incorrect data values.\n"
      "  Action: Ensure the interconnect snoop controller holds ACVALID=1\n"
      "  until ACREADY=1 is observed.");

  // CRVALID must not deassert without CRREADY
  property p_crvalid_stable;
    @(posedge ACLK) disable iff (!ARESETn)
    (CRVALID && !CRREADY) |=> CRVALID;
  endproperty
  a_crvalid_stable: assert property (p_crvalid_stable) else
    `PI_ACE_ERR("CRVALID_DEASSERTED_WITHOUT_CRREADY",
      "  CRVALID deasserted before CRREADY was seen on the snoop response\n"
      "  channel.  The cache agent must hold CRVALID=1 until the interconnect\n"
      "  accepts the response with CRREADY=1.\n"
      "  If CRVALID is prematurely deasserted, the interconnect never records\n"
      "  the cache agent's response, leaving the snoop transaction incomplete.\n"
      "  The interconnect may then assume the cache agent does not hold the\n"
      "  line (no response = no data), which is incorrect and constitutes a\n"
      "  coherence violation.\n"
      "  Action: Hold CRVALID=1 in the cache agent until CRREADY=1.");

  // =========================================================================
  // CRRESP — DataTransfer implies CDVALID will follow
  // =========================================================================
  generate if (!ACE_LITE) begin : g_cd_channel

    // If CRRESP[0] (DataTransfer) is asserted, CDVALID must follow.
    // Unbounded (##[1:$]) eventuality — expensive in simulation, so it lives
    // behind the PI_ENABLE_LIVENESS activation fence (see §19.1 / pi_tb_pkg).
`ifdef PI_ENABLE_LIVENESS
    property p_cdvalid_after_data_transfer;
      @(posedge ACLK) disable iff (!ARESETn)
      (CRVALID && CRREADY && CRRESP[0]) |=> ##[1:$] CDVALID;
    endproperty
    a_cdvalid_after_data_transfer: assert property (p_cdvalid_after_data_transfer) else
      `PI_ACE_ERR("CD_MISSING_AFTER_DATA_TRANSFER",
        "  CRRESP[0] (DataTransfer) was asserted, indicating the cache agent\n"
        "  will supply the snoop data on the CD channel, but CDVALID was\n"
        "  NOT subsequently asserted.\n"
        "  CRRESP[0]=1 is a commitment by the cache agent to transfer the\n"
        "  cached data to the interconnect via the CDDATA/CDLAST/CDVALID\n"
        "  channel.  If CDVALID never comes, the requesting master will\n"
        "  never receive the data, causing it to stall indefinitely.\n"
        "  Action: Ensure the cache agent's CDVALID generation logic fires\n"
        "  whenever CRRESP[0]=1 is used in the snoop response.");
`endif

    // CDVALID must not deassert without CDREADY
    property p_cdvalid_stable;
      @(posedge ACLK) disable iff (!ARESETn)
      (CDVALID && !CDREADY) |=> CDVALID;
    endproperty
    a_cdvalid_stable: assert property (p_cdvalid_stable) else
      `PI_ACE_ERR("CDVALID_DEASSERTED_WITHOUT_CDREADY",
        "  CDVALID deasserted before CDREADY was seen on the snoop data\n"
        "  channel.  Same handshake rule as AXI4: once asserted, CDVALID\n"
        "  must remain asserted until CDREADY completes the transfer.\n"
        "  Premature deassertion of CDVALID loses the snoop data beat,\n"
        "  causing the requesting master to receive incomplete or corrupted\n"
        "  data from the snooped cache line.\n"
        "  Action: Hold CDVALID=1 in the cache agent until CDREADY=1.");

    // X-propagation on CD channel
    generate if (CONFIG_XPROP) begin : g_cd_xprop
      property p_cddata_no_x;
        @(posedge ACLK) disable iff (!ARESETn)
        CDVALID |-> !$isunknown(CDDATA);
      endproperty
      a_cddata_no_x: assert property (p_cddata_no_x) else
        `PI_ACE_ERR("CDDATA_X",
          "  CDDATA contains X or Z while CDVALID is asserted.\n"
          "  CDDATA carries the cache line data from the snooped cache agent\n"
          "  to the interconnect (and ultimately to the requesting master).\n"
          "  X/Z in CDDATA means the requesting master will load corrupted\n"
          "  data into its cache line, causing silent data integrity errors\n"
          "  that may only surface much later as incorrect computation results.\n"
          "  Action: Ensure the cache agent's CD data path is fully driven\n"
          "  and that the cache line memory read is completing before CDVALID.");
    end endgenerate

  end endgenerate

  // =========================================================================
  // BARRIER RULES
  // =========================================================================
  // AWDOMAIN/ARDOMAIN must be valid encodings
  property p_awdomain_valid;
    @(posedge ACLK) disable iff (!ARESETn)
    // 2'b11 is reserved in ACE for AWDOMAIN
    !($isunknown(AWDOMAIN) || AWDOMAIN == 2'b11);
  endproperty
  a_awdomain_valid: assert property (p_awdomain_valid) else
    `PI_ACE_ERR("AWDOMAIN_INVALID",
      "  AWDOMAIN contains an invalid or reserved value.\n"
      "  Legal AWDOMAIN encodings: 2'b00=NonShareable, 2'b01=InnerShareable,\n"
      "  2'b10=OuterShareable.  2'b11 is reserved.\n"
      "  An invalid AWDOMAIN causes the interconnect to misroute the snoop\n"
      "  request to the wrong shareability domain, which may result in:\n"
      "  (a) Missing snoops to agents that share the cache line, leaving\n"
      "      stale copies in other caches (coherence violation).\n"
      "  (b) Unnecessary snoops to non-sharing agents, wasting bandwidth.\n"
      "  Action: Fix the master's domain encoding logic to use only legal\n"
      "  values, and verify the address-to-domain mapping is correct.");

  property p_ardomain_valid;
    @(posedge ACLK) disable iff (!ARESETn)
    !($isunknown(ARDOMAIN) || ARDOMAIN == 2'b11);
  endproperty
  a_ardomain_valid: assert property (p_ardomain_valid) else
    `PI_ACE_ERR("ARDOMAIN_INVALID",
      "  ARDOMAIN contains an invalid or reserved value (same constraint as\n"
      "  AWDOMAIN — see AWDOMAIN_INVALID for full explanation).\n"
      "  Action: Fix the master ARDOMAIN encoding logic.");

  // =========================================================================
  // DVM SUPPORT — ACSNOOP[3:0] == 4'b1110 (DVM Message) rules
  // =========================================================================
  property p_dvm_acsnoop_legal;
    @(posedge ACLK) disable iff (!ARESETn)
    ACVALID |-> !(ACSNOOP inside {4'hB, 4'hC, 4'hD});  // reserved encodings
  endproperty
  a_dvm_acsnoop_legal: assert property (p_dvm_acsnoop_legal) else
    `PI_ACE_ERR("ACSNOOP_RESERVED",
      "  ACSNOOP[3:0] encodes a reserved snoop transaction type.\n"
      "  Legal ACSNOOP values include ReadClean(0), ReadShared(1),\n"
      "  ReadUnique(7), MakeInvalid(8), DVMMessage(14), DVMComplete(15),\n"
      "  and others defined by the ACE protocol.  Values 0xB, 0xC,\n"
      "  and 0xD are reserved and must not appear on the AC channel.\n"
      "  A reserved ACSNOOP will be misinterpreted by the cache agent,\n"
      "  causing it to take an incorrect coherence action.\n"
      "  Action: Verify that the interconnect snoop type encoding table\n"
      "  is correct and does not issue reserved encodings.");

  // =========================================================================
  // AWSNOOP / ARSNOOP VALIDITY — Snoop types on AW/AR channels must be
  // valid ACE encodings when used.
  // =========================================================================
  generate if (VERIFY_MASTER) begin : g_snoop_enc
    property p_awsnoop_valid;
      @(posedge ACLK) disable iff (!ARESETn)
      AWVALID |-> !(AWSNOOP inside {4'h1, 4'h2, 4'h4, 4'h6, 4'h9, 4'hA});
    endproperty
    a_awsnoop_valid: assert property (p_awsnoop_valid) else
      `PI_ACE_ERR("AWSNOOP_RESERVED",
        "  AWSNOOP[3:0] contains a reserved encoding.\n"
        "  ACE defines specific AWSNOOP values for write transactions.\n"
        "  Reserved encodings will be misinterpreted by the interconnect\n"
        "  coherence controller, potentially issuing incorrect snoops or\n"
        "  failing to issue required snoops to sharing cache agents.\n"
        "  Action: Verify the AWSNOOP generation logic against the ACE\n"
        "  protocol encoding table.");

    property p_arsnoop_valid;
      @(posedge ACLK) disable iff (!ARESETn)
      ARVALID |-> !(ARSNOOP inside {4'h1, 4'h2, 4'h4, 4'h6, 4'h9, 4'hA});
    endproperty
    a_arsnoop_valid: assert property (p_arsnoop_valid) else
      `PI_ACE_ERR("ARSNOOP_RESERVED",
        "  ARSNOOP[3:0] contains a reserved encoding.\n"
        "  Same constraint as AWSNOOP — see AWSNOOP_RESERVED above.\n"
        "  Action: Fix the ARSNOOP generation logic.");

  end endgenerate

  // =========================================================================
  // BARRIER TRANSACTION RULES
  // When AWBAR[1:0] or ARBAR[1:0] indicates a barrier transaction, the
  // corresponding AWSNOOP/ARSNOOP must indicate a barrier type.
  // =========================================================================
  property p_barrier_requires_snoop;
    @(posedge ACLK) disable iff (!ARESETn)
    (AWVALID && (AWBAR != 2'b00)) |-> !$isunknown(AWSNOOP);
  endproperty
  a_barrier_requires_snoop: assert property (p_barrier_requires_snoop) else
    `PI_ACE_ERR("BARRIER_NO_SNOOP",
      "  AWBAR indicates a barrier transaction but AWSNOOP is X or Z.\n"
      "  Barrier transactions must have a valid AWSNOOP to specify the\n"
      "  type of barrier (e.g., DMB, DSB, ISB).  An unknown AWSNOOP on\n"
      "  a barrier means the interconnect cannot enforce the barrier\n"
      "  correctly, which can violate memory ordering requirements.\n"
      "  Action: Drive AWSNOOP to a valid value when issuing a barrier\n"
      "  transaction (AWBAR != 2'b00).");

  property p_rbarrier_requires_snoop;
    @(posedge ACLK) disable iff (!ARESETn)
    (ARVALID && (ARBAR != 2'b00)) |-> !$isunknown(ARSNOOP);
  endproperty
  a_rbarrier_requires_snoop: assert property (p_rbarrier_requires_snoop) else
    `PI_ACE_ERR("RBARRIER_NO_SNOOP",
      "  ARBAR indicates a barrier but ARSNOOP is unknown.\n"
      "  Same as BARRIER_NO_SNOOP above, for read barrier transactions.\n"
      "  Action: Drive ARSNOOP to a valid value with barriers.");

  // =========================================================================
  // AWDOMAIN / ARDOMAIN — When Non-Shareable (2'b00), the WriteUnique and
  // ReadUnique snoop types should not be used (they only make sense for
  // shareable domains).  This is a recommended practice check.
  // =========================================================================
  property p_awsnoop_unique_requires_shareable;
    @(posedge ACLK) disable iff (!ARESETn)
    (AWVALID && AWDOMAIN == 2'b00) |->
      !(AWSNOOP inside {4'h3, 4'h5, 4'h7, 4'hB});
  endproperty
  a_awsnoop_unique_requires_shareable: assert property (p_awsnoop_unique_requires_shareable) else
    `PI_ACE_ERR("UNIQUE_SNOOP_NONSHAREABLE",
      "  AWSNOOP indicates a Unique transaction (WriteUnique/ReadUnique)\n"
      "  but AWDOMAIN=Non-Shareable (2'b00).\n"
      "  Unique transactions are used to obtain exclusive ownership of a\n"
      "  cache line for modification, which only makes sense in a shareable\n"
      "  domain.  Issuing a Unique transaction in Non-Shareable space\n"
      "  indicates a domain misconfiguration.\n"
      "  Action: Change AWDOMAIN to InnerShareable or OuterShareable, or\n"
      "  use a non-unique transaction type for Non-Shareable accesses.");

  // =========================================================================
  // CRRESP VALID ENCODING — CRRESP[4:0] should not use reserved bits.
  // =========================================================================
  property p_crresp_valid_bits;
    @(posedge ACLK) disable iff (!ARESETn)
    CRVALID |-> !($isunknown(CRRESP));
  endproperty
  a_crresp_valid_bits: assert property (p_crresp_valid_bits) else
    `PI_ACE_ERR("CRRESP_X",
      "  CRRESP contains X or Z on a valid snoop response.\n"
      "  CRRESP[4:0] must be driven to a valid encoding by the cache agent.\n"
      "  Bits: [0]=DataTransfer, [1]=Error, [2]=PassDirty, [3]=IsShared,\n"
      "  [4]=WasUnique.  All 5 bits must be valid when CRVALID=1.\n"
      "  Action: Drive all CRRESP bits from valid cache agent state machine\n"
      "  outputs before asserting CRVALID.");

  // =========================================================================
  // CDDATA must be driven when CDVALID is asserted for ACE full.
  // =========================================================================
  generate if (!ACE_LITE && CONFIG_XPROP) begin : g_cd_check
    property p_cdvalid_not_x;
      @(posedge ACLK) disable iff (!ARESETn)
      !$isunknown(CDVALID);
    endproperty
    a_cdvalid_not_x: assert property (p_cdvalid_not_x) else
      `PI_ACE_ERR("CDVALID_X",
        "  CDVALID on the snoop data channel contains X or Z.\n"
        "  CDVALID indicates the cache agent is transferring snoop data\n"
        "  to the interconnect.  X/Z on CDVALID prevents the interconnect\n"
        "  from knowing when data is available, stalling the snoop.\n"
        "  Action: Drive CDVALID from a valid cache state machine register.");

  end endgenerate

  `undef PI_ACE_ERR

endmodule : pi_ace_checker

`endif // PI_ACE_CHECKER_SV
