// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 thcoura
// ip_example_conns.sv — IP-Specific Connection File
//
// The "PI" prefix stands for "Programmable Interface".
//
// This is the ONLY file you edit per IP-under-verification.
// The generic modules in sv/ never need to be touched.
//
// ──────────────────────────────────────────────────────────────────────────
// QUICK START
// ──────────────────────────────────────────────────────────────────────────
// 1. Copy this file to ip_my_dut_conns.sv
// 2. For each bus type your design has, uncomment the PI_USE_* define below
// 3. For each bus INSTANCE, instantiate one interface + one conn module
// 4. Wire the interface signals to your DUT ports
//
// The PI_USE_* defines control what gets compiled.  Buses you don't use
// add zero overhead — their code is never seen by the compiler.
// ──────────────────────────────────────────────────────────────────────────

`ifndef IP_EXAMPLE_CONNS_SV
`define IP_EXAMPLE_CONNS_SV

// =========================================================================
// Step 1 — Select which bus protocols your design has
//
// Uncomment the lines for the buses you need.  Leave the rest commented.
// =========================================================================

`define PI_USE_AHB    1     // ← AHB configuration + data slaves
`define PI_USE_APB    1     // ← APB status / interrupt registers
//`define PI_USE_AXI4   1     // ← No AXI4 in this example (commented out)
//`define PI_USE_AXI4S  1     // ← No AXI4-Stream in this example
//`define PI_USE_ACE    1     // ← No ACE in this example

// This single include pulls in ONLY the files for the buses selected above.
`include "pi_bus_includes.svh"

// =========================================================================
// Step 2 — Instantiate the PI testbench communication slave
//
// One instance connects C stimulus to SV testbench via APB.
// The C code accesses PI_COMM_BASE (see pi_comm_cfg.h / pi_comm_cfg_pkg.sv).
// =========================================================================

pi_tb_top u_pi_tb (
  .PCLK    (tb_top.sys_clk),
  .PRESETn (tb_top.sys_resetn),
  .PSEL    (tb_top.comm_psel),
  .PENABLE (tb_top.comm_penable),
  .PADDR   (tb_top.comm_paddr),
  .PWRITE  (tb_top.comm_pwrite),
  .PWDATA  (tb_top.comm_pwdata),
  .PRDATA  (tb_top.comm_prdata),
  .PREADY  (tb_top.comm_pready),
  .PSLVERR (tb_top.comm_pslverr)
);

// =========================================================================
// Step 3 — One interface + one conn module per bus instance
//
// Pattern:  pi_<bus>_if  →  wire DUT signals  →  pi_<bus>_conn
//
// COMM_BASE auto-defaults from pi_comm_cfg_pkg::PI_COMM_BASE — you do NOT
// need to pass it.  Set it once in ip_specific/pi_comm_cfg_pkg.sv.
//
// GATE-LEVEL: everything below attaches to DUT interface signals that synthesis
// flattens/renames, so it is fenced under DISABLE_INTERFACE_CHECK.  Define that
// macro for gate-level runs to compile it all out (the comm slave above stays).
// =========================================================================
`ifndef DISABLE_INTERFACE_CHECK

// -- AHB Instance 0: Configuration Registers (32-bit) --------------------
pi_ahb_if #(.HSIZE_BITS(32)) ahb_cfg_if (.HCLK(dut.ahb_cfg_hclk),
                                           .HRESETn(dut.ahb_cfg_hresetn));
assign ahb_cfg_if.HADDR     = dut.ahb_cfg_haddr;
assign ahb_cfg_if.HTRANS    = dut.ahb_cfg_htrans;
assign ahb_cfg_if.HWRITE    = dut.ahb_cfg_hwrite;
assign ahb_cfg_if.HSIZE     = dut.ahb_cfg_hsize;
assign ahb_cfg_if.HBURST    = dut.ahb_cfg_hburst;
assign ahb_cfg_if.HPROT     = dut.ahb_cfg_hprot;
assign ahb_cfg_if.HWDATA    = dut.ahb_cfg_hwdata;
assign ahb_cfg_if.HRDATA    = dut.ahb_cfg_hrdata;
assign ahb_cfg_if.HREADY    = dut.ahb_cfg_hready;
assign ahb_cfg_if.HRESP     = dut.ahb_cfg_hresp;
assign ahb_cfg_if.HREADYOUT = dut.ahb_cfg_hreadyout;
assign ahb_cfg_if.HSEL      = dut.ahb_cfg_hsel;
assign ahb_cfg_if.HGRANTx   = 16'h0001;
assign ahb_cfg_if.HMASTER   = 4'h0;
assign ahb_cfg_if.HMASTLOCK = 1'b0;
assign ahb_cfg_if.HBUSREQx  = 16'h0001;
assign ahb_cfg_if.HSPLITx   = 16'h0000;

pi_ahb_conn #(
  .BUS_INSTANCE ("AHB_CFG_SLV0"),
  .HSIZE_BITS   (32),
  .AHB_LITE     (1),
  .ERROR_IMPL   (1),
  .WAIT_MAX     (16)
) u_ahb_cfg (.if(ahb_cfg_if));


// -- AHB Instance 1: Data FIFO (32-bit, second AHB of the same type) -----
pi_ahb_if #(.HSIZE_BITS(32)) ahb_data_if (.HCLK(dut.ahb_data_hclk),
                                            .HRESETn(dut.ahb_data_hresetn));
assign ahb_data_if.HADDR     = dut.ahb_data_haddr;
assign ahb_data_if.HTRANS    = dut.ahb_data_htrans;
assign ahb_data_if.HWRITE    = dut.ahb_data_hwrite;
assign ahb_data_if.HSIZE     = dut.ahb_data_hsize;
assign ahb_data_if.HBURST    = dut.ahb_data_hburst;
assign ahb_data_if.HPROT     = dut.ahb_data_hprot;
assign ahb_data_if.HWDATA    = dut.ahb_data_hwdata;
assign ahb_data_if.HRDATA    = dut.ahb_data_hrdata;
assign ahb_data_if.HREADY    = dut.ahb_data_hready;
assign ahb_data_if.HRESP     = dut.ahb_data_hresp;
assign ahb_data_if.HREADYOUT = dut.ahb_data_hreadyout;
assign ahb_data_if.HSEL      = dut.ahb_data_hsel;
assign ahb_data_if.HGRANTx   = 16'h0001;
assign ahb_data_if.HMASTER   = 4'h0;
assign ahb_data_if.HMASTLOCK = 1'b0;
assign ahb_data_if.HBUSREQx  = 16'h0001;
assign ahb_data_if.HSPLITx   = 16'h0000;

pi_ahb_conn #(
  .BUS_INSTANCE ("AHB_DATA_SLV1"),
  .HSIZE_BITS   (32),
  .AHB_LITE     (1),
  .WAIT_MAX     (32)
) u_ahb_data (.if(ahb_data_if));


// -- APB Instance 0: Status / Interrupt Registers ------------------------
pi_apb_if #(.PSEL_N(1), .ADDR_WDTH(10), .DATA_WDTH(32))
    apb_if (.PCLK(dut.apb_pclk), .PRESETn(dut.apb_presetn));
assign apb_if.PSEL    = dut.apb_psel;
assign apb_if.PENABLE = dut.apb_penable;
assign apb_if.PREADY  = dut.apb_pready;
assign apb_if.PADDR   = dut.apb_paddr;
assign apb_if.PWRITE  = dut.apb_pwrite;
assign apb_if.PWDATA  = dut.apb_pwdata;
assign apb_if.PRDATA  = dut.apb_prdata;
assign apb_if.PSLVERR = dut.apb_pslverr;

pi_apb_conn #(.BUS_INSTANCE ("APB_STATUS_SLV0")) u_apb (.if(apb_if));


// =========================================================================
// ADDING MORE INSTANCES — Copy-paste the block above and change labels.
//
// Example: a third AHB slave would be:
//   pi_ahb_if #(.HSIZE_BITS(32)) ahb_extra_if (.HCLK(...), .HRESETn(...));
//   assign ahb_extra_if.HADDR = dut.extra_haddr;
//   ...
//   pi_ahb_conn #(.BUS_INSTANCE("AHB_EXTRA_SLV2"), .HSIZE_BITS(32))
//       u_ahb_extra (.if(ahb_extra_if));
//
// ADDING A NEW BUS TYPE (e.g., AXI4):
//   1. Uncomment `define PI_USE_AXI4 1 at the top of this file
//   2. Add the interface + conn instantiation block below
//   pi_axi4_if #(.DATA_WDTH(64), .ADDR_WDTH(32), .ID_WDTH(4))
//       axi4_if (.ACLK(clk), .ARESETn(rstn));
//   assign axi4_if.AWADDR = dut.axi4_awaddr;
//   ...
//   pi_axi4_conn #(.BUS_INSTANCE("AXI4_DMA_MST0")) u_axi4 (.if(axi4_if));
// =========================================================================

`endif // !DISABLE_INTERFACE_CHECK

`endif // IP_EXAMPLE_CONNS_SV
