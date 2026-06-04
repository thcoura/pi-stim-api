// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 thcoura
// pi_wck_mon_ahb.sv — AHB Write-and-Check Monitor  (self-contained)
//
// Watches the AHB bus wires for write-then-read sequences to the same
// address and verifies the read data in SystemVerilog where $isunknown()
// can detect X/Z — a condition invisible to C code.
//
// Self-contained operation — no DPI, no arm/query handshake:
//   1. Any write transaction to a non-COMM address latches
//      (write_addr, write_data).
//   2. Any read transaction to the same address, following immediately,
//      captures HRDATA from the physical bus wire.
//   3. $isunknown(HRDATA) is evaluated — catches uninitialised registers.
//   4. Masked comparison is performed against write_data.
//   5. On failure: $error fires AND pi_tb_pkg::sv_err_count is incremented
//      (package variable, no hierarchical reference required).
//      pi_comm_slave reads sv_err_count for the SV_ERR_COUNT APB register
//      that C reads via PI_COMM_SVERR at shutdown.
//
// AHB pipeline note:
//   The address phase (HADDR, HTRANS, HWRITE) is captured when HREADY=1.
//   HRDATA/HWDATA become valid one cycle later when HREADY=1 again.
//   This module tracks the pipeline correctly using prev_* registers.
//
// COMM_BASE / COMM_SIZE parameters exclude the testbench communication
// slave address range from WCK tracking so that any flag/trigger/mailbox
// accesses between the WCK write and WCK read do not corrupt the latch.

`ifndef PI_WCK_MON_AHB_SV
`define PI_WCK_MON_AHB_SV

import pi_tb_pkg::*;

module pi_wck_mon_ahb #(
  parameter string     BUS_INSTANCE = "AHB_DEFAULT",
  parameter int        HSIZE_BITS   = 32,
  parameter longint unsigned COMM_BASE = pi_comm_cfg_pkg::PI_COMM_BASE,
  parameter longint unsigned COMM_SIZE = 64'h0000_1800
)(
  // NOTE: COMM_BASE defaults to pi_comm_cfg_pkg::PI_COMM_BASE.
  // Set PI_COMM_BASE in ip_specific/pi_comm_cfg_pkg.sv — it propagates
  // automatically to all WCK monitors.  Override per-instance only if a
  // specific bus interface needs a different exclusion window.
  input logic                   HRESETn,
  input logic                   HCLK,
  input logic [31:0]            HADDR,
  input logic [1:0]             HTRANS,
  input logic                   HWRITE,
  input logic                   HREADY,
  input logic [HSIZE_BITS-1:0]  HRDATA,
  input logic [HSIZE_BITS-1:0]  HWDATA
);

  localparam logic [1:0] IDLE = 2'b00;

  // =========================================================================
  // Exclude communication slave addresses from WCK tracking
  // =========================================================================
  function automatic logic is_comm_addr(input logic [31:0] addr);
    return (addr >= COMM_BASE[31:0]) &&
           (addr <  (COMM_BASE[31:0] + COMM_SIZE[31:0]));
  endfunction

  // =========================================================================
  // AHB pipeline tracking — latch address/direction from the address phase
  // =========================================================================
  logic [31:0] prev_haddr;
  logic [1:0]  prev_htrans;
  logic        prev_hwrite;

  always_ff @(posedge HCLK or negedge HRESETn) begin
    if (!HRESETn) begin
      prev_haddr  <= '0;
      prev_htrans <= IDLE;
      prev_hwrite <= 1'b0;
    end else if (HREADY) begin
      prev_haddr  <= HADDR;
      prev_htrans <= HTRANS;
      prev_hwrite <= HWRITE;
    end
  end

  // =========================================================================
  // WCK write latch — updated on every completed write data phase
  // =========================================================================
  logic [31:0]        wck_wr_addr;
  logic [HSIZE_BITS-1:0] wck_wr_data;
  logic               wck_wr_valid;

  always_ff @(posedge HCLK or negedge HRESETn) begin
    if (!HRESETn) begin
      wck_wr_addr  <= '0;
      wck_wr_data  <= '0;
      wck_wr_valid <= 1'b0;
    end else if (HREADY && (prev_htrans != IDLE) && prev_hwrite
                 && !is_comm_addr(prev_haddr)) begin
      // Write data phase complete for a non-COMM address
      wck_wr_addr  <= prev_haddr;
      wck_wr_data  <= HWDATA;
      wck_wr_valid <= 1'b1;
    end else if (HREADY && (prev_htrans != IDLE) && !prev_hwrite
                 && wck_wr_valid && (prev_haddr == wck_wr_addr)) begin
      // The matching read was just processed — invalidate latch
      wck_wr_valid <= 1'b0;
    end
  end

  // =========================================================================
  // Read data phase evaluation — check HRDATA when read completes
  // =========================================================================
  always_ff @(posedge HCLK) begin
    if (HRESETn && HREADY && (prev_htrans != IDLE) && !prev_hwrite
        && wck_wr_valid && (prev_haddr == wck_wr_addr)
        && !is_comm_addr(prev_haddr)) begin

      automatic string addr_s =
        $sformatf("0x%08h", prev_haddr);

      // -- X/Z check --------------------------------------------------------
      if ($isunknown(HRDATA)) begin
        $display("");
        $display("====================================================================");
        $display("[PI WCK MON AHB][%0t][%s]  X/Z DETECTED ON HRDATA", $time, BUS_INSTANCE);
        $display("====================================================================");
        $display("  Bus Instance : %s", BUS_INSTANCE);
        $display("  HADDR        : %s", addr_s);
        $display("  HRDATA (raw) : %0b  ← contains X or Z", HRDATA);
        $display("  Written data : 0x%0h", wck_wr_data);
        $display("--------------------------------------------------------------------");
        $display("  HRDATA is X/Z.  The C BFM collapsed this to 0 or 1 before");
        $display("  returning it to the volatile read.  The C comparison would");
        $display("  have silently evaluated against garbage.");
        $display("  Cause: register at %s is uninitialised (reset not applied),", addr_s);
        $display("  or the HRDATA mux has no default clause for this address.");
        $display("====================================================================");
        $error("[PI WCK MON AHB][%s] X/Z on HRDATA at %s", BUS_INSTANCE, addr_s);
        // Increment SV error counter readable by C
        pi_tb_pkg::sv_err_count++;

      // -- Value mismatch ---------------------------------------------------
      end else if (HRDATA !== wck_wr_data) begin
        $display("");
        $display("====================================================================");
        $display("[PI WCK MON AHB][%0t][%s]  READBACK MISMATCH", $time, BUS_INSTANCE);
        $display("====================================================================");
        $display("  Bus Instance  : %s", BUS_INSTANCE);
        $display("  HADDR         : %s", addr_s);
        $display("  Written data  : 0x%0h", wck_wr_data);
        $display("  HRDATA (actual): 0x%0h", HRDATA);
        $display("  XOR difference : 0x%0h", HRDATA ^ wck_wr_data);
        $display("--------------------------------------------------------------------");
        $display("  The value on the HRDATA wire does not match the written value.");
        $display("  C root-cause analysis printed to stderr.");
        $display("====================================================================");
        $error("[PI WCK MON AHB][%s] HRDATA mismatch at %s: got 0x%0h expected 0x%0h",
               BUS_INSTANCE, addr_s, HRDATA, wck_wr_data);
        pi_tb_pkg::sv_err_count++;
      end
    end
  end

endmodule : pi_wck_mon_ahb

`endif // PI_WCK_MON_AHB_SV
