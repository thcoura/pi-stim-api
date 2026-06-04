// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 thcoura
// pi_axi4_if.sv — AXI4 Bus Interface Bundle
//
// The "PI" prefix stands for "Programmable Interface".
//
// Bundles all five AXI4 channels into a single SystemVerilog interface.
// Instantiate once per DUT AXI4 interface, connect the DUT ports, then pass
// the interface to the checker, WCK monitor, or pi_axi4_conn module.
//
// Usage:
//   pi_axi4_if #(.DATA_WDTH(64), .ADDR_WDTH(32), .ID_WDTH(4))
//       axi4_if (.ACLK(clk), .ARESETn(rstn));
//   assign axi4_if.AWADDR = dut.axi4_awaddr;
//   ...
//   pi_axi4_conn #(.BUS_INSTANCE("AXI4_DMA")) u_axi4 (.if(axi4_if));

`ifndef PI_AXI4_IF_SV
`define PI_AXI4_IF_SV

interface pi_axi4_if #(
  parameter int DATA_WDTH = 64,
  parameter int ADDR_WDTH = 32,
  parameter int ID_WDTH   = 4,
  parameter int STRB_WDTH = DATA_WDTH/8
)(
  input logic ACLK,
  input logic ARESETn
);

  // Write address channel (AW)
  logic [ID_WDTH-1:0]         AWID;
  logic [ADDR_WDTH-1:0]       AWADDR;
  logic [7:0]                  AWLEN;
  logic [2:0]                  AWSIZE;
  logic [1:0]                  AWBURST;
  logic                        AWLOCK;
  logic [3:0]                  AWCACHE;
  logic [2:0]                  AWPROT;
  logic                        AWVALID;
  logic                        AWREADY;

  // Write data channel (W)
  logic [DATA_WDTH-1:0]       WDATA;
  logic [STRB_WDTH-1:0]       WSTRB;
  logic                        WLAST;
  logic                        WVALID;
  logic                        WREADY;

  // Write response channel (B)
  logic [ID_WDTH-1:0]         BID;
  logic [1:0]                  BRESP;    // OKAY=00 EXOKAY=01 SLVERR=10 DECERR=11
  logic                        BVALID;
  logic                        BREADY;

  // Read address channel (AR)
  logic [ID_WDTH-1:0]         ARID;
  logic [ADDR_WDTH-1:0]       ARADDR;
  logic [7:0]                  ARLEN;
  logic [2:0]                  ARSIZE;
  logic [1:0]                  ARBURST;
  logic                        ARLOCK;
  logic [3:0]                  ARCACHE;
  logic [2:0]                  ARPROT;
  logic                        ARVALID;
  logic                        ARREADY;

  // Read data channel (R)
  logic [ID_WDTH-1:0]         RID;
  logic [DATA_WDTH-1:0]       RDATA;
  logic [1:0]                  RRESP;
  logic                        RLAST;
  logic                        RVALID;
  logic                        RREADY;

  // Low-power interface
  logic                        CSYSREQ;
  logic                        CSYSACK;
  logic                        CACTIVE;

endinterface : pi_axi4_if

`endif // PI_AXI4_IF_SV
