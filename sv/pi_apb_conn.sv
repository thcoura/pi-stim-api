// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 thcoura
// pi_apb_conn.sv — APB Checker + WCK Monitor Connection Bundle
//
// The "PI" prefix stands for "Programmable Interface".
//
// Instantiates BOTH pi_apb_checker and pi_wck_mon_apb from a single
// interface connection.
//
// ONE-LINE USAGE:
//   pi_apb_conn #(.BUS_INSTANCE("APB_STATUS"))
//       u_apb (.if(apb_if));

`ifndef PI_APB_CONN_SV
`define PI_APB_CONN_SV

`include "pi_apb_if.sv"
`include "pi_apb_checker.sv"
`include "pi_wck_mon_apb.sv"
`include "pi_clkrst_checker.sv"

module pi_apb_conn #(
  parameter string BUS_INSTANCE = "APB_DEFAULT",
  parameter int    VERIFY_MASTER = 1,
  parameter int    VERIFY_SLAVE  = 1,
  parameter int    CONFIG_XPROP  = 1,
  // Clock/reset checking on PCLK + PRESETn (see pi_clkrst_checker.sv).
  parameter int    CHECK_CLKRST     = 1,
  parameter int    CLK_CHECK_ACTIVITY = 1,
  parameter int    CLK_PERIOD_PS    = 0,
  parameter int    CLK_PERIOD_TOL_PCT = 10,
  parameter int    CLK_MAX_IDLE_PS  = 1_000_000,
  parameter int    RST_MIN_PS       = 1_000,
  parameter longint unsigned COMM_BASE = pi_comm_cfg_pkg::PI_COMM_BASE,
  parameter longint unsigned COMM_SIZE = 64'h0000_1800
)(
  pi_apb_if #(.PSEL_N(PSEL_N_), .ADDR_WDTH(ADDR_WDTH_), .DATA_WDTH(DATA_WDTH_)) if
);

  // Derive parameters from the interface
  localparam int PSEL_N_   = if.PSEL_N;
  localparam int ADDR_WDTH_ = if.ADDR_WDTH;
  localparam int DATA_WDTH_ = if.DATA_WDTH;

  pi_apb_checker #(
    .BUS_INSTANCE (BUS_INSTANCE),
    .VERIFY_MASTER(VERIFY_MASTER),
    .VERIFY_SLAVE (VERIFY_SLAVE),
    .PSEL_N       (PSEL_N_),
    .ADDR_WDTH    (ADDR_WDTH_),
    .DATA_WDTH    (DATA_WDTH_),
    .CONFIG_XPROP (CONFIG_XPROP)
  ) u_checker (
    .PCLK    (if.PCLK),
    .PRESETn (if.PRESETn),
    .PSEL    (if.PSEL),
    .PENABLE (if.PENABLE),
    .PREADY  (if.PREADY),
    .PADDR   (if.PADDR),
    .PWRITE  (if.PWRITE),
    .PWDATA  (if.PWDATA),
    .PRDATA  (if.PRDATA),
    .PSLVERR (if.PSLVERR)
  );

  pi_wck_mon_apb #(
    .BUS_INSTANCE (BUS_INSTANCE),
    .PSEL_N       (PSEL_N_),
    .ADDR_WDTH    (ADDR_WDTH_),
    .DATA_WDTH    (DATA_WDTH_),
    .COMM_BASE    (COMM_BASE),
    .COMM_SIZE    (COMM_SIZE)
  ) u_wck_mon (
    .PRESETn (if.PRESETn),
    .PCLK    (if.PCLK),
    .PSEL    (if.PSEL),
    .PENABLE (if.PENABLE),
    .PREADY  (if.PREADY),
    .PADDR   (if.PADDR),
    .PWRITE  (if.PWRITE),
    .PWDATA  (if.PWDATA),
    .PRDATA  (if.PRDATA)
  );

  generate if (CHECK_CLKRST) begin : g_clkrst
    pi_clkrst_checker #(
      .INSTANCE       ({BUS_INSTANCE, "_PCLK"}),
      .ACTIVE_LOW     (1),
      .CHECK_ACTIVITY (CLK_CHECK_ACTIVITY),
      .CLK_PERIOD_PS  (CLK_PERIOD_PS),
      .PERIOD_TOL_PCT (CLK_PERIOD_TOL_PCT),
      .MAX_IDLE_PS    (CLK_MAX_IDLE_PS),
      .MIN_RST_PS     (RST_MIN_PS)
    ) u_clkrst (
      .CLK    (if.PCLK),
      .RST_IN (if.PRESETn)
    );
  end endgenerate

endmodule : pi_apb_conn

`endif // PI_APB_CONN_SV
