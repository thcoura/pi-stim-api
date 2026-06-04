// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 thcoura
// pi_ahb_conn.sv — AHB Checker + WCK Monitor Connection Bundle
//
// The "PI" prefix stands for "Programmable Interface".
//
// Instantiates BOTH pi_ahb_checker and pi_wck_mon_ahb from a single
// interface connection.  Use this for the common case where each DUT
// AHB interface needs both a protocol checker and a WCK monitor.
//
// ONE-LINE USAGE (after connecting the interface to your DUT ports):
//   pi_ahb_conn #(.BUS_INSTANCE("AHB_CFG"), .HSIZE_BITS(32))
//       u_ahb_cfg (.if(ahb_cfg_if));
//
// ADVANCED USAGE (individual instances for custom configuration):
//   pi_ahb_checker  #(...) u_chk (.HCLK(if.HCLK), .HRESETn(if.HRESETn), ...);
//   pi_wck_mon_ahb  #(...) u_wck (.HCLK(if.HCLK), .HRESETn(if.HRESETn), ...);

`ifndef PI_AHB_CONN_SV
`define PI_AHB_CONN_SV

`include "pi_ahb_if.sv"
`include "pi_ahb_checker.sv"
`include "pi_wck_mon_ahb.sv"
`include "pi_clkrst_checker.sv"

module pi_ahb_conn #(
  parameter string BUS_INSTANCE   = "AHB_DEFAULT",
  parameter int    HSIZE_BITS     = 32,
  parameter int    VERIFY_MASTER  = 1,
  parameter int    VERIFY_SLAVE   = 1,
  parameter int    AHB_LITE       = 0,
  parameter int    SPLIT_IMPL     = 1,
  parameter int    ERROR_IMPL     = 1,
  parameter int    WAIT_MAX       = 16,
  parameter int    INCR_MAX       = 16,
  // Clock/reset checking on HCLK + HRESETn (see pi_clkrst_checker.sv).
  parameter int    CHECK_CLKRST       = 1,
  parameter int    CLK_CHECK_ACTIVITY = 1,
  parameter int    CLK_PERIOD_PS      = 0,
  parameter int    CLK_PERIOD_TOL_PCT = 10,
  parameter int    CLK_MAX_IDLE_PS    = 1_000_000,
  parameter int    RST_MIN_PS         = 1_000,
  parameter longint unsigned COMM_BASE = pi_comm_cfg_pkg::PI_COMM_BASE,
  parameter longint unsigned COMM_SIZE = 64'h0000_1800,
  parameter int    CONFIG_XPROP   = 1
)(
  pi_ahb_if #(.HSIZE_BITS(HSIZE_BITS)) if
);

  // Protocol checker
  pi_ahb_checker #(
    .BUS_INSTANCE   (BUS_INSTANCE),
    .VERIFY_MASTER  (VERIFY_MASTER),
    .VERIFY_SLAVE   (VERIFY_SLAVE),
    .AHB_LITE       (AHB_LITE),
    .SPLIT_IMPL     (SPLIT_IMPL),
    .ERROR_IMPL     (ERROR_IMPL),
    .WAIT_MAX       (WAIT_MAX),
    .INCR_MAX       (INCR_MAX),
    .HSIZE_BITS     (HSIZE_BITS),
    .CONFIG_XPROP   (CONFIG_XPROP)
  ) u_checker (
    .HRESETn   (if.HRESETn),
    .HCLK      (if.HCLK),
    .HADDR     (if.HADDR),
    .HTRANS    (if.HTRANS),
    .HWRITE    (if.HWRITE),
    .HSIZE     (if.HSIZE),
    .HBURST    (if.HBURST),
    .HPROT     (if.HPROT),
    .HWDATA    (if.HWDATA),
    .HRDATA    (if.HRDATA),
    .HREADY    (if.HREADY),
    .HRESP     (if.HRESP),
    .HREADYOUT (if.HREADYOUT),
    .HSEL      (if.HSEL),
    .HGRANTx   (if.HGRANTx),
    .HMASTER   (if.HMASTER),
    .HMASTLOCK (if.HMASTLOCK),
    .HBUSREQx  (if.HBUSREQx),
    .HSPLITx   (if.HSPLITx)
  );

  // WCK monitor
  pi_wck_mon_ahb #(
    .BUS_INSTANCE (BUS_INSTANCE),
    .HSIZE_BITS   (HSIZE_BITS),
    .COMM_BASE    (COMM_BASE),
    .COMM_SIZE    (COMM_SIZE)
  ) u_wck_mon (
    .HRESETn (if.HRESETn),
    .HCLK    (if.HCLK),
    .HADDR   (if.HADDR),
    .HTRANS  (if.HTRANS),
    .HWRITE  (if.HWRITE),
    .HREADY  (if.HREADY),
    .HRDATA  (if.HRDATA),
    .HWDATA  (if.HWDATA)
  );

  generate if (CHECK_CLKRST) begin : g_clkrst
    pi_clkrst_checker #(
      .INSTANCE       ({BUS_INSTANCE, "_HCLK"}),
      .ACTIVE_LOW     (1),
      .CHECK_ACTIVITY (CLK_CHECK_ACTIVITY),
      .CLK_PERIOD_PS  (CLK_PERIOD_PS),
      .PERIOD_TOL_PCT (CLK_PERIOD_TOL_PCT),
      .MAX_IDLE_PS    (CLK_MAX_IDLE_PS),
      .MIN_RST_PS     (RST_MIN_PS)
    ) u_clkrst (
      .CLK    (if.HCLK),
      .RST_IN (if.HRESETn)
    );
  end endgenerate

endmodule : pi_ahb_conn

`endif // PI_AHB_CONN_SV
