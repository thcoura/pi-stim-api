// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 thcoura
// pi_ace_conn.sv — ACE Checker Connection Bundle
//
// The "PI" prefix stands for "Programmable Interface".
//
// Instantiates the pi_ace_checker from a single interface connection.
// For ACE, the AXI4 base checker (pi_axi4_checker) should also be
// instantiated — see ip_example_conns.sv for the recommended pattern.
//
// ONE-LINE USAGE:
//   pi_ace_conn #(.BUS_INSTANCE("ACE_CACHE"))
//       u_ace (.if(ace_if));

`ifndef PI_ACE_CONN_SV
`define PI_ACE_CONN_SV

`include "pi_ace_if.sv"
`include "pi_ace_checker.sv"
`include "pi_clkrst_checker.sv"

module pi_ace_conn #(
  parameter string BUS_INSTANCE  = "ACE_DEFAULT",
  parameter int    VERIFY_MASTER = 1,
  parameter int    VERIFY_SLAVE  = 1,
  parameter int    ACE_LITE      = 0,
  parameter int    CONFIG_XPROP  = 1,
  // Clock/reset checking on ACLK + ARESETn (see pi_clkrst_checker.sv).
  parameter int    CHECK_CLKRST       = 1,
  parameter int    CLK_CHECK_ACTIVITY = 1,
  parameter int    CLK_PERIOD_PS      = 0,
  parameter int    CLK_PERIOD_TOL_PCT = 10,
  parameter int    CLK_MAX_IDLE_PS    = 1_000_000,
  parameter int    RST_MIN_PS         = 1_000
)(
  pi_ace_if #(.DATA_WDTH(DW_), .ADDR_WDTH(AW_), .ID_WDTH(ID_)) if
);

  localparam int DW_ = if.DATA_WDTH;
  localparam int AW_ = if.ADDR_WDTH;
  localparam int ID_ = if.ID_WDTH;

  pi_ace_checker #(
    .BUS_INSTANCE  (BUS_INSTANCE),
    .VERIFY_MASTER (VERIFY_MASTER),
    .VERIFY_SLAVE  (VERIFY_SLAVE),
    .ACE_LITE      (ACE_LITE),
    .CONFIG_XPROP  (CONFIG_XPROP),
    .DATA_WDTH     (DW_),
    .ADDR_WDTH     (AW_),
    .ID_WDTH       (ID_)
  ) u_checker (
    .ACLK     (if.ACLK),
    .ARESETn  (if.ARESETn),
    .ACADDR   (if.ACADDR),
    .ACSNOOP  (if.ACSNOOP),
    .ACPROT   (if.ACPROT),
    .ACVALID  (if.ACVALID),
    .ACREADY  (if.ACREADY),
    .CRRESP   (if.CRRESP),
    .CRVALID  (if.CRVALID),
    .CRREADY  (if.CRREADY),
    .CDDATA   (if.CDDATA),
    .CDLAST   (if.CDLAST),
    .CDVALID  (if.CDVALID),
    .CDREADY  (if.CDREADY),
    .AWDOMAIN (if.AWDOMAIN),
    .AWBAR    (if.AWBAR),
    .AWSNOOP  (if.AWSNOOP),
    .ARDOMAIN (if.ARDOMAIN),
    .ARBAR    (if.ARBAR),
    .ARSNOOP  (if.ARSNOOP)
  );

  generate if (CHECK_CLKRST) begin : g_clkrst
    pi_clkrst_checker #(
      .INSTANCE       ({BUS_INSTANCE, "_ACLK"}),
      .ACTIVE_LOW     (1),
      .CHECK_ACTIVITY (CLK_CHECK_ACTIVITY),
      .CLK_PERIOD_PS  (CLK_PERIOD_PS),
      .PERIOD_TOL_PCT (CLK_PERIOD_TOL_PCT),
      .MAX_IDLE_PS    (CLK_MAX_IDLE_PS),
      .MIN_RST_PS     (RST_MIN_PS)
    ) u_clkrst (
      .CLK    (if.ACLK),
      .RST_IN (if.ARESETn)
    );
  end endgenerate

endmodule : pi_ace_conn

`endif // PI_ACE_CONN_SV
