// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 thcoura
// pi_bus_includes.svh — Conditional Bus Interface & Connection Includes
//
// The "PI" prefix stands for "Programmable Interface".
//
// Include this file ONCE in your IP-specific connection file.  Define the
// PI_USE_* macros BEFORE including to select which buses your design uses.
//
// USAGE (in your ip_*_conns.sv):
//   `define PI_USE_AHB   1    // ← we have AHB slaves
//   `define PI_USE_APB   1    // ← we have APB slaves
//   // `define PI_USE_AXI4  1 // ← no AXI4 in this design (commented out)
//   `include "pi_bus_includes.svh"
//
// This pulls in ONLY the interface + checker + monitor + connection-module
// files for the buses you selected.  Buses that are not selected add zero
// compilation overhead (no dead code, no unused modules).
//
// After including, you instantiate one interface and one pi_<bus>_conn
// module per bus instance.  See ip_example_conns.sv for the complete pattern.
//
// MULTIPLE INSTANCES of the same bus type:
// Just instantiate the interface + conn module for each instance:
//   pi_ahb_if #(.HSIZE_BITS(32)) ahb0_if (.HCLK(clk), .HRESETn(rstn));
//   // ... wire DUT ports to ahb0_if ...
//   pi_ahb_conn #(.BUS_INSTANCE("AHB_SLV0")) u_ahb0 (.if(ahb0_if));
//
//   pi_ahb_if #(.HSIZE_BITS(32)) ahb1_if (.HCLK(clk), .HRESETn(rstn));
//   // ... wire DUT ports to ahb1_if ...
//   pi_ahb_conn #(.BUS_INSTANCE("AHB_SLV1")) u_ahb1 (.if(ahb1_if));
//
// ZERO INSTANCES of a bus type:
// Simply don't define the PI_USE_* flag for that bus.  Nothing is included.

`ifndef PI_BUS_INCLUDES_SVH
`define PI_BUS_INCLUDES_SVH

// --- Always required --------------------------------------------------------
// The C <-> SV communication slave is testbench infrastructure: it connects to
// testbench-driven signals, NOT to DUT internals, so it survives gate level and
// is ALWAYS compiled (even when DISABLE_INTERFACE_CHECK is set).
`include "pi_tb_pkg.sv"
`include "pi_comm_slave.sv"
`include "pi_tb_top.sv"

// ===========================================================================
// DISABLE_INTERFACE_CHECK — gate-level escape hatch
//
// All protocol checkers, WCK monitors, clock/reset checkers, interface bundles
// and connection modules attach to DUT *interface* signals.  After synthesis
// (gate-level netlist) those internal signal names are flattened / renamed /
// optimised away, so the connections become void and would fail to bind.
//
// Define DISABLE_INTERFACE_CHECK to compile out ALL of that machinery in one
// switch.  Only the communication slave above remains, so the same C stimulus
// still runs against the gate-level DUT — just without interface checking.
//
//   +define+DISABLE_INTERFACE_CHECK     // VCS
//   -define DISABLE_INTERFACE_CHECK      // Xcelium / Questa
//
// The connection files (ip_*_conns.sv) fence their interface + conn
// instantiations under the same macro — see ip_example_conns.sv.
// ===========================================================================
`ifndef DISABLE_INTERFACE_CHECK

// Generic clock + reset checker.  Every pi_<bus>_conn instantiates one for its
// bus clock; it is also available standalone for non-bus clocks (processing
// clocks, pixel clocks, gated clock branches).  See pi_clkrst_checker.sv.
`include "pi_clkrst_checker.sv"

// --- AHB: protocol checker + WCK monitor + interface + connection bundle ----
`ifdef PI_USE_AHB
  `include "pi_ahb_checker.sv"
  `include "pi_wck_mon_ahb.sv"
  `include "pi_ahb_if.sv"
  `include "pi_ahb_conn.sv"
`endif

// --- APB: protocol checker + WCK monitor + interface + connection bundle ----
`ifdef PI_USE_APB
  `include "pi_apb_checker.sv"
  `include "pi_wck_mon_apb.sv"
  `include "pi_apb_if.sv"
  `include "pi_apb_conn.sv"
`endif

// --- AXI4: protocol checker + WCK monitor + interface + connection bundle ---
`ifdef PI_USE_AXI4
  `include "pi_axi4_checker.sv"
  `include "pi_wck_mon_axi4.sv"
  `include "pi_axi4_if.sv"
  `include "pi_axi4_conn.sv"
`endif

// --- AXI4-Stream: protocol checker + interface + connection bundle ----------
// (no WCK monitor — stream interfaces have no write-then-read pattern)
`ifdef PI_USE_AXI4S
  `include "pi_axi4s_checker.sv"
  `include "pi_axi4s_if.sv"
  `include "pi_axi4s_conn.sv"
`endif

// --- ACE: protocol checker + interface + connection bundle ------------------
// (the AXI4 checker + WCK monitor should be instantiated separately via
//  PI_USE_AXI4 if the ACE port also carries AXI4 base traffic)
`ifdef PI_USE_ACE
  `include "pi_ace_checker.sv"
  `include "pi_ace_if.sv"
  `include "pi_ace_conn.sv"
`endif

`endif // !DISABLE_INTERFACE_CHECK

`endif // PI_BUS_INCLUDES_SVH
