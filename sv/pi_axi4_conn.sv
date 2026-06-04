// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 thcoura
// pi_axi4_conn.sv — AXI4 Checker + WCK Monitor Connection Bundle
//
// The "PI" prefix stands for "Programmable Interface".
//
// Instantiates BOTH pi_axi4_checker and pi_wck_mon_axi4 from a single
// interface connection.
//
// ONE-LINE USAGE (bus widths come from the interface, not this module):
//   pi_axi4_if  #(.DATA_WDTH(64), .ADDR_WDTH(32), .ID_WDTH(4)) axi4_if (...);
//   pi_axi4_conn #(.BUS_INSTANCE("AXI4_DMA")) u_axi4 (.if(axi4_if));

`ifndef PI_AXI4_CONN_SV
`define PI_AXI4_CONN_SV

`include "pi_axi4_if.sv"
`include "pi_axi4_checker.sv"
`include "pi_wck_mon_axi4.sv"
`include "pi_clkrst_checker.sv"

module pi_axi4_conn #(
  parameter string BUS_INSTANCE  = "AXI4_DEFAULT",
  parameter int    VERIFY_MASTER = 1,
  parameter int    VERIFY_SLAVE  = 1,
  parameter int    AXI4_LITE     = 0,
  parameter int    CONFIG_XPROP  = 1,
  parameter int    CONFIG_DEAD   = 1,
  parameter int    MAX_LATENCY   = 16,
  // Clock/reset checking on ACLK + ARESETn (see pi_clkrst_checker.sv).
  parameter int    CHECK_CLKRST       = 1,
  parameter int    CLK_CHECK_ACTIVITY = 1,
  parameter int    CLK_PERIOD_PS      = 0,
  parameter int    CLK_PERIOD_TOL_PCT = 10,
  parameter int    CLK_MAX_IDLE_PS    = 1_000_000,
  parameter int    RST_MIN_PS         = 1_000,
  parameter longint unsigned COMM_BASE = pi_comm_cfg_pkg::PI_COMM_BASE,
  parameter longint unsigned COMM_SIZE = 64'h0000_1800
)(
  pi_axi4_if #(.DATA_WDTH(DATA_WDTH_), .ADDR_WDTH(ADDR_WDTH_), .ID_WDTH(ID_WDTH_))
      if
);

  localparam int DATA_WDTH_ = if.DATA_WDTH;
  localparam int ADDR_WDTH_ = if.ADDR_WDTH;
  localparam int ID_WDTH_   = if.ID_WDTH;

  pi_axi4_checker #(
    .BUS_INSTANCE  (BUS_INSTANCE),
    .VERIFY_MASTER (VERIFY_MASTER),
    .VERIFY_SLAVE  (VERIFY_SLAVE),
    .AXI4_LITE     (AXI4_LITE),
    .CONFIG_XPROP  (CONFIG_XPROP),
    .CONFIG_DEAD   (CONFIG_DEAD),
    .MAX_LATENCY   (MAX_LATENCY),
    .DATA_WDTH     (DATA_WDTH_),
    .ADDR_WDTH     (ADDR_WDTH_),
    .ID_WDTH       (ID_WDTH_)
  ) u_checker (
    .ACLK    (if.ACLK),    .ARESETn (if.ARESETn),
    .AWID    (if.AWID),    .AWADDR  (if.AWADDR),
    .AWLEN   (if.AWLEN),   .AWSIZE  (if.AWSIZE),
    .AWBURST (if.AWBURST), .AWLOCK  (if.AWLOCK),
    .AWCACHE (if.AWCACHE), .AWPROT  (if.AWPROT),
    .AWVALID (if.AWVALID), .AWREADY (if.AWREADY),
    .WDATA   (if.WDATA),   .WSTRB   (if.WSTRB),
    .WLAST   (if.WLAST),   .WVALID  (if.WVALID),
    .WREADY  (if.WREADY),
    .BID     (if.BID),     .BRESP   (if.BRESP),
    .BVALID  (if.BVALID),  .BREADY  (if.BREADY),
    .ARID    (if.ARID),    .ARADDR  (if.ARADDR),
    .ARLEN   (if.ARLEN),   .ARSIZE  (if.ARSIZE),
    .ARBURST (if.ARBURST), .ARLOCK  (if.ARLOCK),
    .ARCACHE (if.ARCACHE), .ARPROT  (if.ARPROT),
    .ARVALID (if.ARVALID), .ARREADY (if.ARREADY),
    .RID     (if.RID),     .RDATA   (if.RDATA),
    .RRESP   (if.RRESP),   .RLAST   (if.RLAST),
    .RVALID  (if.RVALID),  .RREADY  (if.RREADY),
    .CSYSREQ (if.CSYSREQ), .CSYSACK (if.CSYSACK),
    .CACTIVE (if.CACTIVE)
  );

  pi_wck_mon_axi4 #(
    .BUS_INSTANCE (BUS_INSTANCE),
    .DATA_WDTH    (DATA_WDTH_),
    .ADDR_WDTH    (ADDR_WDTH_),
    .ID_WDTH      (ID_WDTH_),
    .COMM_BASE    (COMM_BASE),
    .COMM_SIZE    (COMM_SIZE)
  ) u_wck_mon (
    .ARESETn  (if.ARESETn),
    .ACLK     (if.ACLK),
    .AWID     (if.AWID),    .AWADDR  (if.AWADDR),
    .AWVALID  (if.AWVALID), .AWREADY (if.AWREADY),
    .WDATA    (if.WDATA),   .WLAST   (if.WLAST),
    .WVALID   (if.WVALID),  .WREADY  (if.WREADY),
    .BRESP    (if.BRESP),   .BVALID  (if.BVALID),
    .BREADY   (if.BREADY),
    .ARID     (if.ARID),    .ARADDR  (if.ARADDR),
    .ARVALID  (if.ARVALID), .ARREADY (if.ARREADY),
    .RID      (if.RID),     .RDATA   (if.RDATA),
    .RRESP    (if.RRESP),   .RLAST   (if.RLAST),
    .RVALID   (if.RVALID),  .RREADY  (if.RREADY)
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

endmodule : pi_axi4_conn

`endif // PI_AXI4_CONN_SV
