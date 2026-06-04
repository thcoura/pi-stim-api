// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 thcoura
// pi_wck_mon_axi4.sv — AXI4 / ACE Write-and-Check Monitor  (self-contained)
//
// Monitors the AXI4 write and read data channels to detect write-then-read
// sequences to the same address and verify RDATA in SystemVerilog.
//
// Write channel tracking: latches (AWADDR, WDATA) when the AW+W handshakes
// complete for the matching ID.  For stimulus-driven single-outstanding
// transactions, AWLEN=0 (one beat), so WLAST fires on the first W beat.
//
// Read channel tracking: when ARADDR matches the latched write address,
// waits for the R handshake (RVALID+RREADY+RLAST) and evaluates RDATA.
//
// Also handles RRESP=SLVERR/DECERR as a separate failure mode.

`ifndef PI_WCK_MON_AXI4_SV
`define PI_WCK_MON_AXI4_SV

import pi_tb_pkg::*;

module pi_wck_mon_axi4 #(
  parameter string  BUS_INSTANCE = "AXI4_DEFAULT",
  parameter int     DATA_WDTH    = 64,
  parameter int     ADDR_WDTH    = 32,
  parameter int     ID_WDTH      = 4,
  parameter longint unsigned COMM_BASE = pi_comm_cfg_pkg::PI_COMM_BASE,
  parameter longint unsigned COMM_SIZE = 64'h0000_1800
)(
  // NOTE: COMM_BASE defaults to pi_comm_cfg_pkg::PI_COMM_BASE.
  // Set PI_COMM_BASE once in ip_specific/pi_comm_cfg_pkg.sv.
  input logic                 ARESETn,
  input logic                 ACLK,
  // Write address channel
  input logic [ID_WDTH-1:0]  AWID,
  input logic [ADDR_WDTH-1:0] AWADDR,
  input logic                 AWVALID,
  input logic                 AWREADY,
  // Write data channel
  input logic [DATA_WDTH-1:0] WDATA,
  input logic                 WLAST,
  input logic                 WVALID,
  input logic                 WREADY,
  // Write response channel
  input logic [1:0]           BRESP,
  input logic                 BVALID,
  input logic                 BREADY,
  // Read address channel
  input logic [ID_WDTH-1:0]  ARID,
  input logic [ADDR_WDTH-1:0] ARADDR,
  input logic                 ARVALID,
  input logic                 ARREADY,
  // Read data channel
  input logic [ID_WDTH-1:0]  RID,
  input logic [DATA_WDTH-1:0] RDATA,
  input logic [1:0]           RRESP,
  input logic                 RLAST,
  input logic                 RVALID,
  input logic                 RREADY
);

  localparam logic [1:0] SLVERR = 2'b10, DECERR = 2'b11;

  function automatic logic is_comm_addr(input logic [ADDR_WDTH-1:0] addr);
    return ({{(64-ADDR_WDTH){1'b0}},addr} >= COMM_BASE) &&
           ({{(64-ADDR_WDTH){1'b0}},addr} <  COMM_BASE + COMM_SIZE);
  endfunction

  // WCK write latch
  logic [ADDR_WDTH-1:0]  wck_wr_addr;
  logic [DATA_WDTH-1:0]  wck_wr_data;
  logic                   wck_wr_valid;
  logic [ID_WDTH-1:0]    wck_awid_lat;

  // Read address tracking
  logic [ID_WDTH-1:0]    tracked_arid;
  logic                   ar_pending;

  initial begin
    wck_wr_valid = 1'b0;
    ar_pending   = 1'b0;
  end

  // ---------- latch write address -----------------------------------------
  always_ff @(posedge ACLK or negedge ARESETn) begin
    if (!ARESETn) begin
      wck_wr_valid <= 1'b0;
    end else if (AWVALID && AWREADY && !is_comm_addr(AWADDR)) begin
      wck_wr_addr  <= AWADDR;
      wck_awid_lat <= AWID;
      wck_wr_valid <= 1'b0;   // data not yet latched
    end
  end

  // ---------- latch write data (last beat) ---------------------------------
  always_ff @(posedge ACLK) begin
    if (ARESETn && WVALID && WREADY && WLAST && wck_wr_valid == 1'b0) begin
      wck_wr_data  <= WDATA;
      wck_wr_valid <= 1'b1;
    end
  end

  // ---------- track read address -------------------------------------------
  always_ff @(posedge ACLK or negedge ARESETn) begin
    if (!ARESETn) begin
      ar_pending <= 1'b0;
    end else begin
      if (ARVALID && ARREADY && wck_wr_valid
          && (ARADDR == wck_wr_addr) && !is_comm_addr(ARADDR)) begin
        tracked_arid <= ARID;
        ar_pending   <= 1'b1;
      end
      if (ar_pending && RVALID && RREADY && RLAST && (RID == tracked_arid)) begin
        ar_pending <= 1'b0;
      end
    end
  end

  // ---------- evaluate RDATA on read completion ----------------------------
  always_ff @(posedge ACLK) begin
    if (ARESETn && ar_pending && RVALID && RREADY && RLAST
        && (RID == tracked_arid)) begin

      automatic string addr_s = $sformatf("0x%0h", wck_wr_addr);

      // Error response
      if (RRESP == SLVERR || RRESP == DECERR) begin
        $display("");
        $display("====================================================================");
        $display("[PI WCK MON AXI4][%0t][%s]  ERROR RESPONSE ON READBACK",
                 $time, BUS_INSTANCE);
        $display("====================================================================");
        $display("  ARADDR  : %s", addr_s);
        $display("  RRESP   : %0b (%s)", RRESP, (RRESP==SLVERR)?"SLVERR":"DECERR");
        $display("  The slave rejected the readback read.  RDATA is unreliable.");
        $display("====================================================================");
        $error("[PI WCK MON AXI4][%s] RRESP=%0b at %s", BUS_INSTANCE, RRESP, addr_s);
        pi_tb_pkg::sv_err_count++;

      // X/Z check
      end else if ($isunknown(RDATA)) begin
        $display("");
        $display("====================================================================");
        $display("[PI WCK MON AXI4][%0t][%s]  X/Z DETECTED ON RDATA", $time, BUS_INSTANCE);
        $display("====================================================================");
        $display("  Bus Instance : %s", BUS_INSTANCE);
        $display("  ARADDR       : %s", addr_s);
        $display("  RDATA (raw)  : %0b  ← contains X or Z", RDATA);
        $display("  Written data : 0x%0h", wck_wr_data);
        $display("  RRESP        : OKAY — slave responded correctly but data is X/Z.");
        $display("  Cause: register uninitialised or RDATA mux has no default.");
        $display("====================================================================");
        $error("[PI WCK MON AXI4][%s] X/Z on RDATA at %s", BUS_INSTANCE, addr_s);
        pi_tb_pkg::sv_err_count++;

      // Value mismatch
      end else if (RDATA[DATA_WDTH-1:0] !== wck_wr_data[DATA_WDTH-1:0]) begin
        $display("");
        $display("====================================================================");
        $display("[PI WCK MON AXI4][%0t][%s]  READBACK MISMATCH", $time, BUS_INSTANCE);
        $display("====================================================================");
        $display("  Bus Instance   : %s", BUS_INSTANCE);
        $display("  ARADDR         : %s", addr_s);
        $display("  Written data   : 0x%0h", wck_wr_data);
        $display("  RDATA (actual) : 0x%0h", RDATA);
        $display("  XOR difference : 0x%0h", RDATA ^ wck_wr_data);
        $display("====================================================================");
        $error("[PI WCK MON AXI4][%s] RDATA mismatch at %s: got 0x%0h expected 0x%0h",
               BUS_INSTANCE, addr_s, RDATA, wck_wr_data);
        pi_tb_pkg::sv_err_count++;
      end

      wck_wr_valid <= 1'b0;
    end
  end

endmodule : pi_wck_mon_axi4

`endif // PI_WCK_MON_AXI4_SV
