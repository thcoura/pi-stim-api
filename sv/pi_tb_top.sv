// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 thcoura
// pi_tb_top.sv — PI Testbench Top-level Module
//
// Instantiates the pi_comm_slave and exposes its SV helper tasks to the
// testbench hierarchy.  There is no DPI-C in this module: all C↔SV
// communication is through the APB bus transactions that the C testcase
// issues to the pi_comm_slave address window.
//
// Instantiate once in the testbench:
//   pi_tb_top u_pi_tb (
//     .PCLK    (sys_clk),
//     .PRESETn (sys_resetn),
//     .PSEL    (comm_psel),
//     .PENABLE (comm_penable),
//     .PADDR   (comm_paddr),
//     .PWRITE  (comm_pwrite),
//     .PWDATA  (comm_pwdata),
//     .PRDATA  (comm_prdata),
//     .PREADY  (comm_pready),
//     .PSLVERR (comm_pslverr)
//   );
//
// Testbench access pattern (no DPI, just hierarchical tasks):
//   u_pi_tb.pi_tb_set_flag(FLAG_N);
//   u_pi_tb.pi_tb_wait_flag(FLAG_N, 1'b1);
//   u_pi_tb.pi_tb_put_mb(MB_N, 64'hDATA);
//   u_pi_tb.pi_tb_get_mb(MB_N, data_var);

`ifndef PI_TB_TOP_SV
`define PI_TB_TOP_SV

import pi_tb_pkg::*;

module pi_tb_top #(
  parameter int N_FLAGS = 256,
  parameter int N_TRIGS = 256,
  parameter int N_MBS   = 256
)(
  input  logic        PCLK,
  input  logic        PRESETn,
  input  logic        PSEL,
  input  logic        PENABLE,
  input  logic [15:0] PADDR,
  input  logic        PWRITE,
  input  logic [31:0] PWDATA,
  output logic [31:0] PRDATA,
  output logic        PREADY,
  output logic        PSLVERR
);

  // =========================================================================
  // Communication slave
  // =========================================================================
  logic exit_written;
  logic [7:0] exit_code_out;

  pi_comm_slave #(
    .ADDR_WDTH (16),
    .DATA_WDTH (32),
    .N_FLAGS   (N_FLAGS),
    .N_TRIGS   (N_TRIGS),
    .N_MBS     (N_MBS)
  ) u_comm (
    .PCLK        (PCLK),
    .PRESETn     (PRESETn),
    .PSEL        (PSEL),
    .PENABLE     (PENABLE),
    .PADDR       (PADDR),
    .PWRITE      (PWRITE),
    .PWDATA      (PWDATA),
    .PRDATA      (PRDATA),
    .PREADY      (PREADY),
    .PSLVERR     (PSLVERR),
    .exit_written(exit_written),
    .exit_code_out(exit_code_out)
  );

  // =========================================================================
  // Proxy tasks — forward to the comm slave so testbench code can call
  // u_pi_tb.pi_tb_set_flag(n) without knowing the internal hierarchy.
  // =========================================================================

  task automatic pi_tb_set_flag(input int unsigned n);
    u_comm.pi_tb_set_flag(n);
  endtask

  task automatic pi_tb_clear_flag(input int unsigned n);
    u_comm.pi_tb_clear_flag(n);
  endtask

  task automatic pi_tb_wait_flag(input int unsigned n, input logic state);
    u_comm.pi_tb_wait_flag(n, state);
  endtask

  task automatic pi_tb_set_trigger(input int unsigned n);
    u_comm.pi_tb_set_trigger(n);
  endtask

  task automatic pi_tb_wait_trigger(input int unsigned n);
    u_comm.pi_tb_wait_trigger(n);
  endtask

  task automatic pi_tb_put_mb(input int unsigned n, input logic [63:0] data);
    u_comm.pi_tb_put_mb(n, data);
  endtask

  task automatic pi_tb_get_mb(input int unsigned n, output logic [63:0] data);
    u_comm.pi_tb_get_mb(n, data);
  endtask

  task automatic pi_tb_barrier_set_thresh(
    input int unsigned n,
    input int unsigned threshold
  );
    u_comm.pi_tb_barrier_set_thresh(n, threshold);
  endtask

  task automatic pi_tb_barrier_wait(input int unsigned n);
    u_comm.pi_tb_barrier_wait(n);
  endtask

  // Note: SV error counting is now done directly via the package variable
  // pi_tb_pkg::sv_err_count.  Protocol checkers and WCK monitors increment
  // it without any hierarchical reference.  pi_comm_slave reads the package
  // variable to serve the SV_ERR_COUNT APB register that C reads at shutdown.

endmodule : pi_tb_top

`endif // PI_TB_TOP_SV
