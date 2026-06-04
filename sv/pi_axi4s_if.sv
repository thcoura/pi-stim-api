// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 thcoura
// pi_axi4s_if.sv — AXI4-Stream Bus Interface Bundle
//
// The "PI" prefix stands for "Programmable Interface".
//
// Bundles all AXI4-Stream signals into a single SystemVerilog interface.
// Instantiate once per DUT stream interface, connect the DUT ports, then pass
// the interface to the checker or pi_axi4s_conn module.
//
// Usage:
//   pi_axi4s_if #(.DATA_WDTH_BYTES(8), .ID_WDTH(4))
//       axis_if (.ACLK(clk), .ARESETn(rstn));
//   assign axis_if.TDATA = dut.stream_tdata;
//   ...
//   pi_axi4s_conn #(.BUS_INSTANCE("AXI4S_DATA")) u_axis (.if(axis_if));

`ifndef PI_AXI4S_IF_SV
`define PI_AXI4S_IF_SV

interface pi_axi4s_if #(
  parameter int DATA_WDTH_BYTES = 8,
  parameter int ID_WDTH         = 4,
  parameter int DEST_WDTH       = 4,
  parameter int USER_WDTH       = 16
)(
  input logic ACLK,
  input logic ARESETn
);

  logic                           TVALID;
  logic                           TREADY;
  logic [DATA_WDTH_BYTES*8-1:0]   TDATA;
  logic [DATA_WDTH_BYTES-1:0]     TSTRB;
  logic [DATA_WDTH_BYTES-1:0]     TKEEP;
  logic                           TLAST;
  logic [ID_WDTH-1:0]             TID;
  logic [DEST_WDTH-1:0]           TDEST;
  logic [USER_WDTH-1:0]           TUSER;

endinterface : pi_axi4s_if

`endif // PI_AXI4S_IF_SV
