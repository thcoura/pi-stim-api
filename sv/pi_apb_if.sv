// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 thcoura
// pi_apb_if.sv — APB Bus Interface Bundle
//
// The "PI" prefix stands for "Programmable Interface".
//
// Bundles all APB signals into a single SystemVerilog interface.
// Instantiate once per DUT APB slave, connect the DUT ports, then pass
// the interface to the checker, WCK monitor, or pi_apb_conn module.
//
// Usage:
//   pi_apb_if #(.PSEL_N(1), .ADDR_WDTH(10), .DATA_WDTH(32))
//       apb_if (.PCLK(clk), .PRESETn(rstn));
//   assign apb_if.PSEL    = dut.apb_psel;
//   assign apb_if.PENABLE = dut.apb_penable;
//   ...
//   pi_apb_conn #(.BUS_INSTANCE("APB_STAT")) u_apb (.if(apb_if));

`ifndef PI_APB_IF_SV
`define PI_APB_IF_SV

interface pi_apb_if #(
  parameter int PSEL_N    = 1,
  parameter int ADDR_WDTH = 32,
  parameter int DATA_WDTH = 32
)(
  input logic PCLK,
  input logic PRESETn
);

  // Bridge-driven
  logic [PSEL_N-1:0]     PSEL;
  logic                   PENABLE;
  logic [ADDR_WDTH-1:0]   PADDR;
  logic                   PWRITE;    // 1=write 0=read
  logic [DATA_WDTH-1:0]   PWDATA;

  // Slave-driven
  logic [DATA_WDTH-1:0]   PRDATA;
  logic                   PREADY;
  logic                   PSLVERR;

endinterface : pi_apb_if

`endif // PI_APB_IF_SV
