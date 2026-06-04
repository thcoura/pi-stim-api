// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 thcoura
// ip_example_axi4s_conns.sv — AXI4-Stream Connection Example (template)
//
// The "PI" prefix stands for "Programmable Interface".
//
// Standalone per-bus example showing how to attach the PI AXI4-Stream checker
// to a DUT stream interface.  Copy and adapt for your design.
//
// ──────────────────────────────────────────────────────────────────────────
// HOW TO USE
//   1. Copy this file (or its Step-3 block) into your own ip_*_conns.sv.
//   2. Adjust the stream widths and wire your DUT ports.
//   3. The comm slave (pi_tb_top) is NOT instantiated here — it belongs in your
//      main connection file and must exist exactly ONCE per testbench.
//
// COMBINING WITH OTHER CONNECTION FILES
//   pi_bus_includes.svh is include-guarded, so when several connection files
//   are compiled together, define ALL the PI_USE_* macros you need BEFORE the
//   single effective `include "pi_bus_includes.svh"`, and keep exactly one
//   pi_tb_top instance (in your main file).
//
// GATE-LEVEL
//   Everything that touches DUT interface signals is fenced under
//   DISABLE_INTERFACE_CHECK.  Define that macro for gate-level runs to compile
//   it all out (synthesis flattens/renames the internal signals wired below).
// ──────────────────────────────────────────────────────────────────────────

`ifndef IP_EXAMPLE_AXI4S_CONNS_SV
`define IP_EXAMPLE_AXI4S_CONNS_SV

// Step 1 — select the bus and pull in only its files.
`define PI_USE_AXI4S  1
`include "pi_bus_includes.svh"

// Step 2 — interface + conn instantiation (touches DUT signals → fenced).
`ifndef DISABLE_INTERFACE_CHECK

// -- AXI4-Stream Instance 0: 32-bit data stream -------------------------------
pi_axi4s_if #(.DATA_WDTH_BYTES(4), .ID_WDTH(4), .DEST_WDTH(4), .USER_WDTH(1))
    axis_if (.ACLK(dut.axis_aclk), .ARESETn(dut.axis_aresetn));
assign axis_if.TVALID = dut.axis_tvalid;
assign axis_if.TREADY = dut.axis_tready;
assign axis_if.TDATA  = dut.axis_tdata;
assign axis_if.TSTRB  = dut.axis_tstrb;
assign axis_if.TKEEP  = dut.axis_tkeep;
assign axis_if.TLAST  = dut.axis_tlast;
assign axis_if.TID    = dut.axis_tid;
assign axis_if.TDEST  = dut.axis_tdest;
assign axis_if.TUSER  = dut.axis_tuser;

pi_axi4s_conn #(
  .BUS_INSTANCE       ("AXI4S_DATA"),
  .CHECK_CLKRST       (1),   // also check ACLK / ARESETn (default)
  .CLK_CHECK_ACTIVITY (1)    // stream clock is free-running
) u_axis (.if(axis_if));

// -- Add more stream instances by repeating the block with a new label --------
//   pi_axi4s_if #(...) axis2_if (.ACLK(...), .ARESETn(...));
//   // ... wire DUT ports to axis2_if ...
//   pi_axi4s_conn #(.BUS_INSTANCE("AXI4S_CTRL")) u_axis2 (.if(axis2_if));

`endif // !DISABLE_INTERFACE_CHECK

`endif // IP_EXAMPLE_AXI4S_CONNS_SV
