// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 thcoura
// pi_axi4s_conn.sv — AXI4-Stream Checker Connection Bundle
//
// The "PI" prefix stands for "Programmable Interface".
//
// Instantiates the pi_axi4s_checker from a single interface connection.
// AXI4-Stream has no WCK monitor (stream interfaces carry data without
// a write-then-read-to-same-address pattern).
//
// ONE-LINE USAGE:
//   pi_axi4s_conn #(.BUS_INSTANCE("AXI4S_DATA"))
//       u_axis (.if(axis_if));

`ifndef PI_AXI4S_CONN_SV
`define PI_AXI4S_CONN_SV

`include "pi_axi4s_if.sv"
`include "pi_axi4s_checker.sv"
`include "pi_clkrst_checker.sv"

module pi_axi4s_conn #(
  parameter string BUS_INSTANCE  = "AXI4S_DEFAULT",
  parameter int    VERIFY_MASTER = 1,
  parameter int    VERIFY_SLAVE  = 1,
  parameter int    CONFIG_XPROP  = 1,
  parameter int    MAXWAITS      = 16,
  // Clock/reset checking on ACLK + ARESETn (see pi_clkrst_checker.sv).
  parameter int    CHECK_CLKRST       = 1,
  parameter int    CLK_CHECK_ACTIVITY = 1,
  parameter int    CLK_PERIOD_PS      = 0,
  parameter int    CLK_PERIOD_TOL_PCT = 10,
  parameter int    CLK_MAX_IDLE_PS    = 1_000_000,
  parameter int    RST_MIN_PS         = 1_000
)(
  pi_axi4s_if #(.DATA_WDTH_BYTES(DW_), .ID_WDTH(ID_), .DEST_WDTH(DEST_),
                .USER_WDTH(USER_)) if
);

  localparam int DW_   = if.DATA_WDTH_BYTES;
  localparam int ID_   = if.ID_WDTH;
  localparam int DEST_ = if.DEST_WDTH;
  localparam int USER_ = if.USER_WDTH;

  pi_axi4s_checker #(
    .BUS_INSTANCE    (BUS_INSTANCE),
    .VERIFY_MASTER   (VERIFY_MASTER),
    .VERIFY_SLAVE    (VERIFY_SLAVE),
    .DATA_WDTH_BYTES (DW_),
    .ID_WDTH         (ID_),
    .DEST_WDTH       (DEST_),
    .USER_WDTH       (USER_),
    .CONFIG_XPROP    (CONFIG_XPROP),
    .MAXWAITS        (MAXWAITS)
  ) u_checker (
    .ACLK    (if.ACLK),
    .ARESETn (if.ARESETn),
    .TVALID  (if.TVALID),
    .TREADY  (if.TREADY),
    .TDATA   (if.TDATA),
    .TSTRB   (if.TSTRB),
    .TKEEP   (if.TKEEP),
    .TLAST   (if.TLAST),
    .TID     (if.TID),
    .TDEST   (if.TDEST),
    .TUSER   (if.TUSER)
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

endmodule : pi_axi4s_conn

`endif // PI_AXI4S_CONN_SV
