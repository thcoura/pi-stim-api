// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 thcoura
// pi_ace_if.sv — ACE Bus Interface Bundle
//
// The "PI" prefix stands for "Programmable Interface".
//
// Bundles all ACE signals (full AXI4 channels + snoop channels) into a single
// SystemVerilog interface.  Instantiate once per DUT ACE interface, connect
// the DUT ports, then pass the interface to the checker or pi_ace_conn module.
//
// Usage:
//   pi_ace_if #(.DATA_WDTH(64), .ADDR_WDTH(32), .ID_WDTH(4))
//       ace_if (.ACLK(clk), .ARESETn(rstn));
//   assign ace_if.AWADDR = dut.ace_awaddr;
//   ...
//   pi_ace_conn #(.BUS_INSTANCE("ACE_CACHE")) u_ace (.if(ace_if));

`ifndef PI_ACE_IF_SV
`define PI_ACE_IF_SV

interface pi_ace_if #(
  parameter int DATA_WDTH = 64,
  parameter int ADDR_WDTH = 32,
  parameter int ID_WDTH   = 4
)(
  input logic ACLK,
  input logic ARESETn
);

  // ---- AXI4 base channels (all five) --------------------------------------
  // Write address (AW)
  logic [ID_WDTH-1:0]     AWID;
  logic [ADDR_WDTH-1:0]   AWADDR;
  logic [7:0]              AWLEN;
  logic [2:0]              AWSIZE;
  logic [1:0]              AWBURST;
  logic                    AWLOCK;
  logic [3:0]              AWCACHE;
  logic [2:0]              AWPROT;
  logic                    AWVALID;
  logic                    AWREADY;

  // Write data (W)
  logic [DATA_WDTH-1:0]   WDATA;
  logic [DATA_WDTH/8-1:0]  WSTRB;
  logic                    WLAST;
  logic                    WVALID;
  logic                    WREADY;

  // Write response (B)
  logic [ID_WDTH-1:0]     BID;
  logic [1:0]              BRESP;
  logic                    BVALID;
  logic                    BREADY;

  // Read address (AR)
  logic [ID_WDTH-1:0]     ARID;
  logic [ADDR_WDTH-1:0]   ARADDR;
  logic [7:0]              ARLEN;
  logic [2:0]              ARSIZE;
  logic [1:0]              ARBURST;
  logic                    ARLOCK;
  logic [3:0]              ARCACHE;
  logic [2:0]              ARPROT;
  logic                    ARVALID;
  logic                    ARREADY;

  // Read data (R)
  logic [ID_WDTH-1:0]     RID;
  logic [DATA_WDTH-1:0]   RDATA;
  logic [1:0]              RRESP;
  logic                    RLAST;
  logic                    RVALID;
  logic                    RREADY;

  // ---- ACE snoop channels -------------------------------------------------
  // Snoop address (AC) — interconnect -> master
  logic [ADDR_WDTH-1:0]   ACADDR;
  logic [3:0]              ACSNOOP;
  logic [2:0]              ACPROT;
  logic                    ACVALID;
  logic                    ACREADY;

  // Snoop response (CR) — master -> interconnect
  logic [4:0]              CRRESP;
  logic                    CRVALID;
  logic                    CRREADY;

  // Snoop data (CD) — master -> interconnect (ACE full only)
  logic [DATA_WDTH-1:0]   CDDATA;
  logic                    CDLAST;
  logic                    CDVALID;
  logic                    CDREADY;

  // Barrier signals (AW/AR channel extensions)
  logic [1:0]              AWDOMAIN;
  logic [1:0]              AWBAR;
  logic [3:0]              AWSNOOP;
  logic [1:0]              ARDOMAIN;
  logic [1:0]              ARBAR;
  logic [3:0]              ARSNOOP;

endinterface : pi_ace_if

`endif // PI_ACE_IF_SV
