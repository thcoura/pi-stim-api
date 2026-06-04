// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 thcoura
// ip_example_ace_conns.sv — ACE Connection Example (template)
//
// The "PI" prefix stands for "Programmable Interface".
//
// Standalone per-bus example showing how to attach the PI ACE checker to a DUT
// ACE interface.  Copy and adapt for your design.
//
// ──────────────────────────────────────────────────────────────────────────
// HOW TO USE
//   1. Copy this file (or its Step-3 block) into your own ip_*_conns.sv.
//   2. Adjust the widths and wire your DUT ports.
//   3. The comm slave (pi_tb_top) is NOT instantiated here — it belongs in your
//      main connection file and must exist exactly ONCE per testbench.
//
// ACE = AXI4 base channels + snoop channels.  pi_ace_conn checks the SNOOP and
// barrier/domain behaviour.  To also check the AXI4 base traffic on the same
// port, additionally define PI_USE_AXI4 and instantiate a pi_axi4_conn on the
// same AW/W/B/AR/R signals (see the commented block below).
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

`ifndef IP_EXAMPLE_ACE_CONNS_SV
`define IP_EXAMPLE_ACE_CONNS_SV

// Step 1 — select the bus(es) and pull in only their files.
`define PI_USE_ACE   1
// `define PI_USE_AXI4  1   // ← uncomment to also check the AXI4 base traffic
`include "pi_bus_includes.svh"

// Step 2 — interface + conn instantiation (touches DUT signals → fenced).
`ifndef DISABLE_INTERFACE_CHECK

// -- ACE Instance 0: cache-coherent master ------------------------------------
pi_ace_if #(.DATA_WDTH(64), .ADDR_WDTH(32), .ID_WDTH(4))
    ace_if (.ACLK(dut.ace_aclk), .ARESETn(dut.ace_aresetn));

// AXI4 base channels (checked by an optional parallel pi_axi4_conn — see below)
assign ace_if.AWID    = dut.ace_awid;
assign ace_if.AWADDR  = dut.ace_awaddr;
assign ace_if.AWLEN   = dut.ace_awlen;
assign ace_if.AWSIZE  = dut.ace_awsize;
assign ace_if.AWBURST = dut.ace_awburst;
assign ace_if.AWLOCK  = dut.ace_awlock;
assign ace_if.AWCACHE = dut.ace_awcache;
assign ace_if.AWPROT  = dut.ace_awprot;
assign ace_if.AWVALID = dut.ace_awvalid;
assign ace_if.AWREADY = dut.ace_awready;
assign ace_if.WDATA   = dut.ace_wdata;
assign ace_if.WSTRB   = dut.ace_wstrb;
assign ace_if.WLAST   = dut.ace_wlast;
assign ace_if.WVALID  = dut.ace_wvalid;
assign ace_if.WREADY  = dut.ace_wready;
assign ace_if.BID     = dut.ace_bid;
assign ace_if.BRESP   = dut.ace_bresp;
assign ace_if.BVALID  = dut.ace_bvalid;
assign ace_if.BREADY  = dut.ace_bready;
assign ace_if.ARID    = dut.ace_arid;
assign ace_if.ARADDR  = dut.ace_araddr;
assign ace_if.ARLEN   = dut.ace_arlen;
assign ace_if.ARSIZE  = dut.ace_arsize;
assign ace_if.ARBURST = dut.ace_arburst;
assign ace_if.ARLOCK  = dut.ace_arlock;
assign ace_if.ARCACHE = dut.ace_arcache;
assign ace_if.ARPROT  = dut.ace_arprot;
assign ace_if.ARVALID = dut.ace_arvalid;
assign ace_if.ARREADY = dut.ace_arready;
assign ace_if.RID     = dut.ace_rid;
assign ace_if.RDATA   = dut.ace_rdata;
assign ace_if.RRESP   = dut.ace_rresp;
assign ace_if.RLAST   = dut.ace_rlast;
assign ace_if.RVALID  = dut.ace_rvalid;
assign ace_if.RREADY  = dut.ace_rready;

// Snoop address channel (AC) — interconnect → master
assign ace_if.ACADDR  = dut.ace_acaddr;
assign ace_if.ACSNOOP = dut.ace_acsnoop;
assign ace_if.ACPROT  = dut.ace_acprot;
assign ace_if.ACVALID = dut.ace_acvalid;
assign ace_if.ACREADY = dut.ace_acready;
// Snoop response channel (CR) — master → interconnect
assign ace_if.CRRESP  = dut.ace_crresp;
assign ace_if.CRVALID = dut.ace_crvalid;
assign ace_if.CRREADY = dut.ace_crready;
// Snoop data channel (CD) — master → interconnect
assign ace_if.CDDATA  = dut.ace_cddata;
assign ace_if.CDLAST  = dut.ace_cdlast;
assign ace_if.CDVALID = dut.ace_cdvalid;
assign ace_if.CDREADY = dut.ace_cdready;
// Barrier / domain extensions on AW and AR
assign ace_if.AWDOMAIN = dut.ace_awdomain;
assign ace_if.AWBAR    = dut.ace_awbar;
assign ace_if.AWSNOOP  = dut.ace_awsnoop;
assign ace_if.ARDOMAIN = dut.ace_ardomain;
assign ace_if.ARBAR    = dut.ace_arbar;
assign ace_if.ARSNOOP  = dut.ace_arsnoop;

pi_ace_conn #(
  .BUS_INSTANCE       ("ACE_CACHE"),
  .CHECK_CLKRST       (1),   // also check ACLK / ARESETn (default)
  .CLK_CHECK_ACTIVITY (1)    // ACE clock is free-running
) u_ace (.if(ace_if));

// -- Optional: check the AXI4 base traffic on the same port -------------------
// Requires `define PI_USE_AXI4 above.  Reuse a pi_axi4_if wired to the same
// AW/W/B/AR/R signals and instantiate pi_axi4_conn alongside u_ace.
//   pi_axi4_if #(.DATA_WDTH(64), .ADDR_WDTH(32), .ID_WDTH(4))
//       ace_axi4_if (.ACLK(dut.ace_aclk), .ARESETn(dut.ace_aresetn));
//   assign ace_axi4_if.AWID = dut.ace_awid;  // ... etc ...
//   pi_axi4_conn #(.BUS_INSTANCE("ACE_CACHE_AXI4")) u_ace_axi4 (.if(ace_axi4_if));

`endif // !DISABLE_INTERFACE_CHECK

`endif // IP_EXAMPLE_ACE_CONNS_SV
