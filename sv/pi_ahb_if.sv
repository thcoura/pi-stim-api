// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 thcoura
// pi_ahb_if.sv — AHB Bus Interface Bundle
//
// The "PI" prefix stands for "Programmable Interface".
//
// Bundles all AHB master and slave signals into a single SystemVerilog
// interface.  Instantiate once per DUT bus interface, connect the DUT
// ports to the interface signals, then pass the interface to the checker,
// WCK monitor, or the bundled pi_ahb_conn module.
//
// Usage:
//   pi_ahb_if #(.HSIZE_BITS(32)) ahb_cfg_if (.HCLK(clk), .HRESETn(rstn));
//   assign ahb_cfg_if.HADDR  = dut.cfg_haddr;
//   assign ahb_cfg_if.HTRANS = dut.cfg_htrans;
//   ...
//   pi_ahb_conn #(.BUS_INSTANCE("AHB_CFG"), .HSIZE_BITS(32))
//       u_ahb_cfg (.if(ahb_cfg_if));
//
// Or connect directly in the DUT instantiation:
//   pi_ahb_if #(.HSIZE_BITS(32)) ahb_cfg_if (
//     .HCLK(clk), .HRESETn(rstn),
//     .HADDR(dut.cfg_haddr), .HTRANS(dut.cfg_htrans), ...
//   );

`ifndef PI_AHB_IF_SV
`define PI_AHB_IF_SV

interface pi_ahb_if #(
  parameter int HSIZE_BITS = 32
)(
  input logic HCLK,
  input logic HRESETn
);

  // Master-driven address / control
  logic [31:0]            HADDR;
  logic [1:0]             HTRANS;    // IDLE=00 BUSY=01 NSEQ=10 SEQ=11
  logic                   HWRITE;    // 1=write 0=read
  logic [2:0]             HSIZE;     // 000=8b 001=16b 010=32b 011=64b ...
  logic [2:0]             HBURST;    // SINGLE=000 INCR=001 WRAP4=010 ...
  logic [3:0]             HPROT;

  // Write data
  logic [HSIZE_BITS-1:0]  HWDATA;

  // Slave-driven response
  logic [HSIZE_BITS-1:0]  HRDATA;
  logic                   HREADY;    // bus-level ready (mux output)
  logic [1:0]             HRESP;    // OKAY=00 ERROR=01 RETRY=10 SPLIT=11
  logic                   HREADYOUT; // slave's own ready

  // Decoder
  logic                   HSEL;

  // Arbitration (ignored for AHB-Lite)
  logic [15:0]            HGRANTx;
  logic [3:0]             HMASTER;
  logic                   HMASTLOCK;
  logic [15:0]            HBUSREQx;
  logic [15:0]            HSPLITx;

endinterface : pi_ahb_if

`endif // PI_AHB_IF_SV
