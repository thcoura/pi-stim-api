// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 thcoura
// pi_comm_slave.sv — PI Testbench Communication Slave
//
// Implements the memory-mapped register set that provides flag, trigger,
// and mailbox communication between the C stimulus and the SV testbench.
// There is no DPI-C: the C code accesses this slave through ordinary bus
// transactions; the SV testbench accesses its internal registers through
// standard hierarchical references or the helper tasks defined at the
// bottom of this module.
//
// Bus interface: APB (the simplest protocol for a register slave).
// If your testbench uses AHB or another protocol, wrap this module with
// a thin adapter that drives the APB ports from your bus signals.
//
// Address map (PADDR offsets from the slave's base address):
//   0x000 + n*4   FLAG[n]             n=0..255  RW  sticky 1-bit flag
//   0x400 + n*4   TRIGGER[n]          n=0..255  RW  self-clearing trigger
//   0x800 + n*8   MB_DATA_LO[n]       n=0..255  RW  mailbox lower 32 bits
//   0x804 + n*8   MB_DATA_HI[n]       n=0..255  RW  mailbox upper 32 bits
//   0x1000+ n*4   MB_STAT[n]          n=0..255  RW  bit[0]=valid
//   0x1400        EXIT_CODE                    WO  C writes to end simulation
//   0x1404        SV_ERR_COUNT                 RW  SV increments per $error
//   0x1500+ n*4   BARRIER_THRESH[n]   n=0..63   RW  set threshold
//   0x1600+ n*4   BARRIER_ENTER[n]    n=0..63   WO  C writes 1 on arrival
//   0x1700+ n*4   BARRIER_RELEASE[n]  n=0..63   RO  C polls for release
//
// SV testbench access pattern:
//   Read a flag : u_comm.flag_reg[n]
//   Set a flag  : u_comm.pi_tb_set_flag(n)
//   Wait flag   : u_comm.pi_tb_wait_flag(n, 1'b1)
//   Put mailbox : u_comm.pi_tb_put_mb(n, 64'hDATA)
//   Get mailbox : u_comm.pi_tb_get_mb(n, data_var)
//   Check errors: u_comm.sv_err_count

`ifndef PI_COMM_SLAVE_SV
`define PI_COMM_SLAVE_SV

module pi_comm_slave #(
  parameter int ADDR_WDTH = 16,  // must cover offset 0x1800
  parameter int DATA_WDTH = 32,
  parameter int N_FLAGS   = 256,
  parameter int N_TRIGS   = 256,
  parameter int N_MBS     = 256,
  parameter int N_BARRIERS = 64
)(
  // APB slave interface
  input  logic                  PCLK,
  input  logic                  PRESETn,
  input  logic                  PSEL,
  input  logic                  PENABLE,
  input  logic [ADDR_WDTH-1:0]  PADDR,
  input  logic                  PWRITE,
  input  logic [DATA_WDTH-1:0]  PWDATA,
  output logic [DATA_WDTH-1:0]  PRDATA,
  output logic                  PREADY,
  output logic                  PSLVERR,
  // Simulation-end event (pulse when EXIT_CODE is written by C)
  output logic                  exit_written,
  output logic [7:0]            exit_code_out
);

  // =========================================================================
  // Internal register arrays
  // =========================================================================
  logic [31:0] flag_reg    [N_FLAGS-1:0];
  logic [31:0] trig_reg    [N_TRIGS-1:0];
  logic [31:0] mb_lo_reg   [N_MBS-1:0];
  logic [31:0] mb_hi_reg   [N_MBS-1:0];
  logic [31:0] mb_stat_reg [N_MBS-1:0];
  logic [31:0] exit_reg;

  // Barrier registers
  logic [31:0] barr_thresh_reg  [N_BARRIERS-1:0];
  logic [31:0] barr_count_reg   [N_BARRIERS-1:0];
  logic [31:0] barr_release_reg [N_BARRIERS-1:0];
  // sv_err_count lives in pi_tb_pkg so all checker and monitor modules can
  // increment it without hierarchical references.  This slave reads it to
  // serve the SV_ERR_COUNT APB register that C reads at shutdown.
  assign exit_code_out = exit_reg[7:0];

  initial begin
    integer i;
    for (i = 0; i < N_FLAGS; i++)    flag_reg[i]    = '0;
    for (i = 0; i < N_TRIGS; i++)    trig_reg[i]    = '0;
    for (i = 0; i < N_MBS;   i++)    mb_lo_reg[i]   = '0;
    for (i = 0; i < N_MBS;   i++)    mb_hi_reg[i]   = '0;
    for (i = 0; i < N_MBS;   i++)    mb_stat_reg[i] = '0;
    for (i = 0; i < N_BARRIERS; i++) barr_thresh_reg[i]  = '0;
    for (i = 0; i < N_BARRIERS; i++) barr_count_reg[i]   = '0;
    for (i = 0; i < N_BARRIERS; i++) barr_release_reg[i] = '0;
    exit_reg     = 32'hFFFF_FFFF;  // sentinel: not yet written
    exit_written = 1'b0;
  end

  // =========================================================================
  // APB response — single-cycle latency, always ready, never errors
  // =========================================================================
  assign PREADY  = 1'b1;
  assign PSLVERR = 1'b0;

  // =========================================================================
  // Address decode helper — converts byte offset into resource and index
  // =========================================================================
  typedef enum logic [3:0] {
    RES_FLAG        = 4'd0,
    RES_TRIG        = 4'd1,
    RES_MB_LO       = 4'd2,
    RES_MB_HI       = 4'd3,
    RES_MB_STAT     = 4'd4,
    RES_EXIT        = 4'd5,
    RES_SVERR       = 4'd6,
    RES_NONE        = 4'd7,
    RES_BARR_THRESH = 4'd8,
    RES_BARR_ENTER  = 4'd9,
    RES_BARR_RELEASE= 4'd10
  } resource_t;

  function automatic void decode_addr(
    input  logic [ADDR_WDTH-1:0] addr,
    output resource_t             res,
    output int                   idx
  );
    if      (addr[ADDR_WDTH-1:10] == '0 && addr[9:2] < N_FLAGS)
      begin res = RES_FLAG;    idx = int'(addr[9:2]); end
    else if (addr >= 16'h0400 && addr < 16'h0800)
      begin res = RES_TRIG;    idx = int'((addr - 16'h0400) >> 2); end
    else if (addr >= 16'h0800 && addr < 16'h1000 && addr[2] == 1'b0)
      begin res = RES_MB_LO;   idx = int'((addr - 16'h0800) >> 3); end
    else if (addr >= 16'h0804 && addr < 16'h1004 && addr[2] == 1'b1)
      begin res = RES_MB_HI;   idx = int'((addr - 16'h0804) >> 3); end
    else if (addr >= 16'h1000 && addr < 16'h1400)
      begin res = RES_MB_STAT; idx = int'((addr - 16'h1000) >> 2); end
    else if (addr == 16'h1400)
      begin res = RES_EXIT;    idx = 0; end
    else if (addr == 16'h1404)
      begin res = RES_SVERR;   idx = 0; end
    else if (addr >= 16'h1500 && addr < 16'h1600)
      begin res = RES_BARR_THRESH; idx = int'((addr - 16'h1500) >> 2); end
    else if (addr >= 16'h1600 && addr < 16'h1700)
      begin res = RES_BARR_ENTER;  idx = int'((addr - 16'h1600) >> 2); end
    else if (addr >= 16'h1700 && addr < 16'h1800)
      begin res = RES_BARR_RELEASE; idx = int'((addr - 16'h1700) >> 2); end
    else
      begin res = RES_NONE;    idx = 0; end
  endfunction

  // =========================================================================
  // Write logic
  // =========================================================================
  always_ff @(posedge PCLK or negedge PRESETn) begin
    if (!PRESETn) begin
      exit_written <= 1'b0;
    end else begin
      exit_written <= 1'b0;   // pulse for one cycle

      if (PSEL && PENABLE && PWRITE) begin
        resource_t res; int idx;
        decode_addr(PADDR, res, idx);
        case (res)
          RES_FLAG:    if (idx < N_FLAGS) flag_reg[idx]    <= PWDATA;
          RES_TRIG:    if (idx < N_TRIGS) trig_reg[idx]   <= PWDATA;
          RES_MB_LO:   if (idx < N_MBS)  mb_lo_reg[idx]   <= PWDATA;
          RES_MB_HI:   if (idx < N_MBS)  mb_hi_reg[idx]   <= PWDATA;
          RES_MB_STAT: if (idx < N_MBS)  mb_stat_reg[idx] <= PWDATA;
          RES_EXIT: begin
            exit_reg     <= PWDATA;
            exit_written <= 1'b1;
          end
          RES_SVERR:   pi_tb_pkg::sv_err_count <= int unsigned'(PWDATA);
          RES_BARR_THRESH: if (idx < N_BARRIERS) begin
            barr_thresh_reg[idx] <= PWDATA;
            barr_count_reg[idx]  <= '0;
            barr_release_reg[idx]<= '0;
          end
          RES_BARR_ENTER: if (idx < N_BARRIERS) begin
            /* C writes 1 to signal arrival.  Count is incremented
               combinatorially in the barrier state machine below. */
          end
          default: ;
        endcase
      end
    end
  end

  // =========================================================================
  // Read logic (combinational — APB PRDATA)
  // =========================================================================
  always_comb begin
    resource_t res; int idx;
    PRDATA = 32'h0;
    if (PSEL && !PWRITE) begin
      decode_addr(PADDR, res, idx);
      case (res)
        RES_FLAG:    if (idx < N_FLAGS) PRDATA = flag_reg[idx];
        RES_TRIG:    if (idx < N_TRIGS) PRDATA = trig_reg[idx];
        RES_MB_LO:   if (idx < N_MBS)  PRDATA = mb_lo_reg[idx];
        RES_MB_HI:   if (idx < N_MBS)  PRDATA = mb_hi_reg[idx];
        RES_MB_STAT: if (idx < N_MBS)  PRDATA = mb_stat_reg[idx];
        RES_EXIT:    PRDATA = exit_reg;
        RES_SVERR:   PRDATA = 32'(pi_tb_pkg::sv_err_count);
        RES_BARR_THRESH: if (idx < N_BARRIERS) PRDATA = barr_thresh_reg[idx];
        RES_BARR_ENTER:  if (idx < N_BARRIERS) PRDATA = barr_count_reg[idx];
        RES_BARR_RELEASE:if (idx < N_BARRIERS) PRDATA = barr_release_reg[idx];
        default:     PRDATA = 32'hDEAD_BEEF;
      endcase
    end
  end

  // =========================================================================
  // SV testbench helper tasks
  // Call via hierarchical reference, e.g.:  tb_top.u_comm.pi_tb_set_flag(3)
  // =========================================================================

  task automatic pi_tb_set_flag(input int unsigned n);
    if (n < N_FLAGS) flag_reg[n] = 32'h1;
  endtask

  task automatic pi_tb_clear_flag(input int unsigned n);
    if (n < N_FLAGS) flag_reg[n] = 32'h0;
  endtask

  task automatic pi_tb_wait_flag(
    input int  unsigned n,
    input logic         desired_state
  );
    while (flag_reg[n][0] !== desired_state) @(posedge PCLK);
  endtask

  task automatic pi_tb_set_trigger(input int unsigned n);
    if (n < N_TRIGS) trig_reg[n] = 32'h1;
  endtask

  task automatic pi_tb_wait_trigger(input int unsigned n);
    while (trig_reg[n][0] !== 1'b1) @(posedge PCLK);
    trig_reg[n] = 32'h0;  // consume
  endtask

  task automatic pi_tb_put_mb(
    input int unsigned  n,
    input logic [63:0]  data
  );
    if (n < N_MBS) begin
      mb_lo_reg[n]   = data[31:0];
      mb_hi_reg[n]   = data[63:32];
      mb_stat_reg[n] = 32'h1;
    end
  endtask

  task automatic pi_tb_get_mb(
    input  int unsigned  n,
    output logic [63:0]  data
  );
    if (n < N_MBS) begin
      while (mb_stat_reg[n][0] !== 1'b1) @(posedge PCLK);
      data = {mb_hi_reg[n], mb_lo_reg[n]};
      mb_stat_reg[n] = 32'h0;
    end
  endtask

  // Increment the SV error counter — call this wherever $error is fired
  // by protocol checkers or WCK monitors so C can read the total at shutdown.
  task automatic pi_tb_barrier_set_thresh(
    input int unsigned n,
    input int unsigned threshold
  );
    if (n < N_BARRIERS) begin
      barr_thresh_reg[n]  = 32'(threshold);
      barr_count_reg[n]   = '0;
      barr_release_reg[n] = '0;
    end
  endtask

  task automatic pi_tb_barrier_wait(
    input int unsigned n
  );
    if (n < N_BARRIERS) begin
      // Arrive at the barrier
      barr_count_reg[n] <= barr_count_reg[n] + 1;
      if (barr_thresh_reg[n] == '0 ||
          barr_count_reg[n] >= barr_thresh_reg[n]) begin
        barr_release_reg[n] = 32'h1;
        barr_count_reg[n]   = '0;
      end
      // Wait for release
      while (barr_release_reg[n][0] !== 1'b1) @(posedge PCLK);
      // Reading the release register resets it — do that in the next cycle
      @(posedge PCLK);
      barr_release_reg[n] = '0;
      barr_count_reg[n]   = '0;
    end
  endtask

  task automatic pi_tb_sv_error;
    pi_tb_pkg::sv_err_count++;
  endtask

  // =========================================================================
  // Barrier state machine
  //
  // Two-phase per barrier index:
  //   PHASE_ARRIVE: threads arrive (C writes BARRIER_ENTER).  Count
  //                 increments.  When count reaches threshold, release is
  //                 asserted and we move to PHASE_RELEASE.
  //   PHASE_RELEASE: threads poll BARRIER_RELEASE.  When a read on
  //                  BARRIER_RELEASE is seen by the APB read logic above,
  //                  the count resets and release clears, going back to
  //                  PHASE_ARRIVE.
  //
  // The APB write to BARRIER_ENTER is detected combinatorially (PSEL &
  // PENABLE & PWRITE & res==RES_BARR_ENTER).  We use a flag to increment
  // exactly once per write transaction.
  // =========================================================================
  genvar gi;
  generate for (gi = 0; gi < N_BARRIERS; gi++) begin : g_barrier

    // Track whether we've already counted this write transaction
    logic enter_pending;

    always_ff @(posedge PCLK or negedge PRESETn) begin
      if (!PRESETn) begin
        barr_count_reg[gi]    <= '0;
        barr_release_reg[gi]  <= '0;
        enter_pending         <= 1'b0;
      end else begin
        // Detect a fresh APB write to BARRIER_ENTER for this index
        if (PSEL && PENABLE && PWRITE) begin
          resource_t w_res; int w_idx;
          decode_addr(PADDR, w_res, w_idx);
          if (w_res == RES_BARR_ENTER && w_idx == gi && !enter_pending) begin
            enter_pending <= 1'b1;
          end
        end

        // On the cycle after write is detected, increment count
        if (enter_pending) begin
          enter_pending <= 1'b0;
          if (barr_thresh_reg[gi] == '0) begin
            // threshold = 0: release immediately
            barr_release_reg[gi] <= 32'h1;
            barr_count_reg[gi]   <= '0;
          end else begin
            barr_count_reg[gi] <= barr_count_reg[gi] + 1;
            if (barr_count_reg[gi] + 1 >= barr_thresh_reg[gi]) begin
              barr_release_reg[gi] <= 32'h1;
              barr_count_reg[gi]   <= '0;
            end
          end
        end

        // When C reads BARRIER_RELEASE while release=1, reset for next round
        if (barr_release_reg[gi][0] && PSEL && !PWRITE) begin
          resource_t r_res; int r_idx;
          decode_addr(PADDR, r_res, r_idx);
          if (r_res == RES_BARR_RELEASE && r_idx == gi) begin
            barr_release_reg[gi] <= '0;
            barr_count_reg[gi]   <= '0;
          end
        end
      end
    end

  end endgenerate

  // =========================================================================
  // Simulation-end monitor
  // Watches exit_written pulse and calls $finish.
  // =========================================================================
  always @(posedge PCLK) begin
    if (exit_written) begin
      automatic int ec = int'(exit_reg[7:0]);
      $display("");
      $display("================================================================================");
      $display("[PI COMM SLAVE] C stimulus wrote EXIT_CODE = 0x%02h", exit_reg[7:0]);
      $display("  Result      : %s", (ec == 0) ? "PASS" : "FAIL");
      $display("  C errors    : embedded in exit code low nibble");
      $display("  SV errors   : %0d  (from protocol checkers + WCK monitors)",
               pi_tb_pkg::sv_err_count);
      $display("================================================================================");
      $display("");
      if (ec != 0 || pi_tb_pkg::sv_err_count != 0)
        $error("[PI API] Test FAILED — exit code 0x%02h, SV errors = %0d",
               exit_reg[7:0], pi_tb_pkg::sv_err_count);
      $finish;
    end
  end

endmodule : pi_comm_slave

`endif // PI_COMM_SLAVE_SV
