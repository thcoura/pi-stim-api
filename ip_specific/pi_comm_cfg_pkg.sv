// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 thcoura
// pi_comm_cfg_pkg.sv — PI Communication Channel Configuration  (SV side)
//
// =========================================================================
// THIS FILE BELONGS TO YOUR PROJECT — EDIT IT FOR YOUR IP / SoC.
// =========================================================================
//
// This package is the SystemVerilog mirror of ip_specific/pi_comm_cfg.h.
// Every channel definition here must match the corresponding #define in
// that C header.  When you add or change a channel, update BOTH files.
//
// Import this package wherever the SV testbench references communication
// channel indices:
//
//     import pi_comm_cfg_pkg::*;
//
//     u_pi_tb.pi_tb_set_flag(PI_FLAG_CFG_DONE);
//     u_pi_tb.pi_tb_wait_flag(PI_FLAG_TB_DATA_READY, 1'b1);
//     u_pi_tb.pi_tb_put_mb(PI_MB_CFG_PARAMS, 64'h00A000_0010);
//
// =========================================================================
// SYNCHRONISATION WITH pi_comm_cfg.h
// =========================================================================
//
// The two files must define the same base address and the same indices.
// A mismatch causes the C and SV sides to address different registers in
// the communication slave, producing silent protocol failures that are very
// hard to debug.
//
// Recommended workflow:
//   1. Edit pi_comm_cfg.h to add/change a channel.
//   2. Immediately update the matching entry in this file.
//   3. Run a grep to verify: the same symbolic name must appear in both
//      files with the same numeric value.

`ifndef PI_COMM_CFG_PKG_SV
`define PI_COMM_CFG_PKG_SV

package pi_comm_cfg_pkg;

  // =========================================================================
  // PI_COMM_BASE — must match #define PI_COMM_BASE in pi_comm_cfg.h
  // =========================================================================
  parameter longint unsigned PI_COMM_BASE = 64'hFFFF_0000;

  // =========================================================================
  // FLAGS  (indices 0..255)
  // Sticky 1-bit channels.  One direction per index.
  // =========================================================================

  // C→SV: C has finished register configuration and is ready for stimulus
  parameter int unsigned PI_FLAG_CFG_DONE        = 0;

  // SV→C: testbench has prepared receive data and C can proceed
  parameter int unsigned PI_FLAG_TB_DATA_READY   = 1;

  // SV→C: testbench detected an error and requests the test to abort
  parameter int unsigned PI_FLAG_TB_ABORT        = 2;

  // C→SV: C has entered the main test loop (past initialisation)
  parameter int unsigned PI_FLAG_TEST_ACTIVE     = 3;

  // SV→C: testbench DUT reset has completed and registers are stable
  parameter int unsigned PI_FLAG_DUT_RESET_DONE  = 4;

  // =========================================================================
  // TRIGGERS  (indices 256..511)
  // Self-clearing events.  Setter writes 1; getter polls then writes 0.
  // =========================================================================

  // C→SV: C is ready to receive the next data beat from the testbench
  parameter int unsigned PI_TRIG_C_READY         = 256;

  // C→SV: C has completed its current transmit operation
  parameter int unsigned PI_TRIG_TX_DONE         = 257;

  // SV→C: testbench has a new command/instruction ready for C
  parameter int unsigned PI_TRIG_CMD_READY       = 258;

  // =========================================================================
  // MAILBOXES  (indices 512..767)
  // One-direction, one-element deep, 64-bit data.
  // =========================================================================

  // SV→C: testbench sends configuration parameters before the test starts
  //        Encoding: bits[63:32]=unused  bits[31:16]=baud_divisor
  //                  bits[15:0]=packet_length
  parameter int unsigned PI_MB_CFG_PARAMS        = 512;

  // C→SV: C sends the expected CRC-32 of a transmitted packet
  //        Encoding: bits[63:32]=packet_id  bits[31:0]=crc32_value
  parameter int unsigned PI_MB_TX_CRC            = 513;

  // SV→C: testbench sends one byte of an expected receive stream
  //        Encoding: bits[7:0]=byte_value
  parameter int unsigned PI_MB_RX_EXPECT_BYTE    = 514;

  // C→SV: C reports the measured transfer latency (bus cycles)
  //        Encoding: bits[63:0]=latency_in_cycles
  parameter int unsigned PI_MB_LATENCY_REPORT    = 515;

  // SV→C: testbench sends a 64-bit error injection descriptor
  //        Encoding: bits[63:32]=address  bits[31:0]=corrupt_mask
  parameter int unsigned PI_MB_ERR_INJECT        = 516;

  // =========================================================================
  // Convenience: direction labels for documentation in SV testbench code
  // =========================================================================
  // Use as a comment convention, not as runtime values.
  //
  //   C_TO_SV = 0  — C is the setter/writer; SV is the getter/reader
  //   SV_TO_C = 1  — SV is the setter/writer; C is the getter/reader

endpackage : pi_comm_cfg_pkg

`endif // PI_COMM_CFG_PKG_SV
