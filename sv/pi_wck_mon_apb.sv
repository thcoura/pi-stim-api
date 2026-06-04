// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 thcoura
// pi_wck_mon_apb.sv — APB Write-and-Check Monitor  (self-contained)
//
// APB has no address pipeline — the address, write data, and direction are
// all stable from SETUP through the end of the ACCESS phase.
// A write completes at the rising edge where PSEL=PENABLE=PREADY=PWRITE=1.
// A read  completes at the rising edge where PSEL=PENABLE=PREADY=PWRITE=0.
// PRDATA is valid exactly at that read-completion edge.

`ifndef PI_WCK_MON_APB_SV
`define PI_WCK_MON_APB_SV

import pi_tb_pkg::*;

module pi_wck_mon_apb #(
  parameter string  BUS_INSTANCE = "APB_DEFAULT",
  parameter int     PSEL_N       = 4,
  parameter int     ADDR_WDTH    = 32,
  parameter int     DATA_WDTH    = 32,
  parameter longint unsigned COMM_BASE = pi_comm_cfg_pkg::PI_COMM_BASE,
  parameter longint unsigned COMM_SIZE = 64'h0000_1800
)(
  // NOTE: COMM_BASE defaults to pi_comm_cfg_pkg::PI_COMM_BASE.
  // Set PI_COMM_BASE once in ip_specific/pi_comm_cfg_pkg.sv.
  input logic                   PRESETn,
  input logic                   PCLK,
  input logic [PSEL_N-1:0]      PSEL,
  input logic                   PENABLE,
  input logic                   PREADY,
  input logic [ADDR_WDTH-1:0]   PADDR,
  input logic                   PWRITE,
  input logic [DATA_WDTH-1:0]   PWDATA,
  input logic [DATA_WDTH-1:0]   PRDATA
);

  function automatic logic is_comm_addr(input logic [ADDR_WDTH-1:0] addr);
    return ({{(64-ADDR_WDTH){1'b0}}, addr} >= COMM_BASE) &&
           ({{(64-ADDR_WDTH){1'b0}}, addr} <  COMM_BASE + COMM_SIZE);
  endfunction

  // WCK write latch
  logic [ADDR_WDTH-1:0] wck_wr_addr;
  logic [DATA_WDTH-1:0] wck_wr_data;
  logic                  wck_wr_valid;

  initial wck_wr_valid = 1'b0;

  // Capture write completions
  always_ff @(posedge PCLK or negedge PRESETn) begin
    if (!PRESETn) begin
      wck_wr_valid <= 1'b0;
    end else if ((|PSEL) && PENABLE && PREADY && PWRITE
                 && !is_comm_addr(PADDR)) begin
      wck_wr_addr  <= PADDR;
      wck_wr_data  <= PWDATA;
      wck_wr_valid <= 1'b1;
    end else if ((|PSEL) && PENABLE && PREADY && !PWRITE
                 && wck_wr_valid && (PADDR == wck_wr_addr)) begin
      wck_wr_valid <= 1'b0;
    end
  end

  // Check read completions
  always_ff @(posedge PCLK) begin
    if (PRESETn && (|PSEL) && PENABLE && PREADY && !PWRITE
        && wck_wr_valid && (PADDR == wck_wr_addr)
        && !is_comm_addr(PADDR)) begin

      automatic string addr_s = $sformatf("0x%0h", PADDR);

      if ($isunknown(PRDATA)) begin
        $display("");
        $display("====================================================================");
        $display("[PI WCK MON APB][%0t][%s]  X/Z DETECTED ON PRDATA", $time, BUS_INSTANCE);
        $display("====================================================================");
        $display("  Bus Instance : %s", BUS_INSTANCE);
        $display("  PADDR        : %s", addr_s);
        $display("  PRDATA (raw) : %0b  ← contains X or Z", PRDATA);
        $display("  Written data : 0x%0h", wck_wr_data);
        $display("--------------------------------------------------------------------");
        $display("  PRDATA is X/Z at APB transfer completion (PSEL=PENABLE=PREADY=1).");
        $display("  The slave must drive PRDATA before asserting PREADY.");
        $display("  Cause: register uninitialised, or PRDATA mux missing default.");
        $display("====================================================================");
        $error("[PI WCK MON APB][%s] X/Z on PRDATA at %s", BUS_INSTANCE, addr_s);
        pi_tb_pkg::sv_err_count++;

      end else if (PRDATA !== wck_wr_data) begin
        $display("");
        $display("====================================================================");
        $display("[PI WCK MON APB][%0t][%s]  READBACK MISMATCH", $time, BUS_INSTANCE);
        $display("====================================================================");
        $display("  Bus Instance   : %s", BUS_INSTANCE);
        $display("  PADDR          : %s", addr_s);
        $display("  Written data   : 0x%0h", wck_wr_data);
        $display("  PRDATA (actual): 0x%0h", PRDATA);
        $display("  XOR difference : 0x%0h", PRDATA ^ wck_wr_data);
        $display("====================================================================");
        $error("[PI WCK MON APB][%s] PRDATA mismatch at %s: got 0x%0h expected 0x%0h",
               BUS_INSTANCE, addr_s, PRDATA, wck_wr_data);
        pi_tb_pkg::sv_err_count++;
      end
    end
  end

endmodule : pi_wck_mon_apb

`endif // PI_WCK_MON_APB_SV
