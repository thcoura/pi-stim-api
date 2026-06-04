/* SPDX-License-Identifier: Apache-2.0 */
/* Copyright 2026 thcoura */
/*
 * pi_comm_cfg.h — PI Communication Channel Configuration  (C side)
 *
 * =========================================================================
 * THIS FILE BELONGS TO YOUR PROJECT — EDIT IT FOR YOUR IP / SoC.
 * =========================================================================
 *
 * This header defines:
 *   1. PI_COMM_BASE — where the communication slave lives in your SoC
 *                     address map.  Must be a 4 KB-aligned region that
 *                     the C stimulus can reach through the bus fabric.
 *   2. Named indices for every flag, trigger, and mailbox channel.
 *
 * Include this file BEFORE pi_capi.h in your main C file:
 *
 *     #define PI_CAPI_IMPLEMENTATION
 *     #include "pi_comm_cfg.h"        ← sets PI_COMM_BASE and names
 *     #include "pi_capi.h"            ← uses PI_COMM_BASE via #ifndef guard
 *
 * The SV mirror of this file is:  ip_specific/pi_comm_cfg_pkg.sv
 * Keep both files in sync.  When you add a channel here, add it there too.
 *
 * =========================================================================
 * HOW TO CHOOSE PI_COMM_BASE
 * =========================================================================
 *
 * The communication slave must occupy a 6 KB window (0x1800 bytes) that:
 *   (a) Does NOT overlap with any real DUT register in the SoC map.
 *   (b) IS reachable by the C stimulus through the bus fabric (through
 *       the ISS, BFM, or whatever drives the processor-side bus).
 *   (c) The WCK monitors on the DUT buses are parameterised with the same
 *       COMM_BASE and COMM_SIZE so they exclude communication accesses from
 *       write-tracking.
 *
 * Common choices:
 *   - Top of 32-bit address space: 0xFFFF_0000 (default, simulation-only)
 *   - A hole in the peripheral map declared as "testbench reserved"
 *   - A dedicated testbench APB decode region (e.g. 0xE000_0000)
 *
 * =========================================================================
 * CHANNEL INDEX RANGES  (recommended, not enforced)
 * =========================================================================
 *
 *   Flags     0 … 255    sticky 1-bit status, one-direction per index
 *   Triggers  256 … 511  self-clearing events, one-direction per index
 *   Mailboxes 512 … 767  64-bit data + valid, one-direction per index
 *
 * Using non-overlapping ranges makes it obvious from the index alone what
 * kind of resource is being used, even without the macro name in front.
 *
 * =========================================================================
 * DIRECTION CONVENTION
 * =========================================================================
 *
 *   C→SV : C writes / sets / puts;  SV reads / waits / gets
 *   SV→C : SV writes internally;    C reads / polls / gets
 *
 * Each index must be used in ONE direction only.  Using both C and SV as
 * setters on the same flag index creates a race condition.
 *
 * =========================================================================
 * EXAMPLE PROJECT TOPOLOGY (fictitious UART + DMA IP)
 * =========================================================================
 *
 *   Flag  0  CFG_DONE     C→SV  C signals it has finished configuration
 *   Flag  1  TB_READY     SV→C  SV signals receive data is prepared
 *   Flag  2  ABORT        SV→C  SV requests test abort (error injected)
 *
 *   Trig 256  C_READY     C→SV  C ready for next data beat (per-beat sync)
 *   Trig 257  TX_DONE     C→SV  C finished transmitting all bytes
 *
 *   MB  512  CFG_PARAMS   SV→C  SV sends baud-rate / packet-length params
 *   MB  513  TX_CRC       C→SV  C sends expected CRC for SV scoreboard
 *   MB  514  RX_BEAT      SV→C  SV sends one byte of receive stream
 */

#ifndef PI_COMM_CFG_H
#define PI_COMM_CFG_H

/* =========================================================================
 * PI_COMM_BASE — base address of the testbench communication slave
 *
 * Change this to match your SoC address map.  The WCK monitor COMM_BASE
 * parameters in ip_specific/ip_*_conns.sv must match this value.
 * ========================================================================= */
#define PI_COMM_BASE   0xFFFF0000u

/* =========================================================================
 * FLAGS  (indices 0..255)
 * One-direction, sticky.  Read without consuming.
 * ========================================================================= */

/* C→SV: C has finished register configuration and is ready for stimulus */
#define PI_FLAG_CFG_DONE         0u

/* SV→C: testbench has prepared receive data and C can proceed */
#define PI_FLAG_TB_DATA_READY    1u

/* SV→C: testbench detected an error and requests the test to abort */
#define PI_FLAG_TB_ABORT         2u

/* C→SV: C has entered the main test loop (past initialisation) */
#define PI_FLAG_TEST_ACTIVE      3u

/* SV→C: testbench DUT reset has completed and registers are stable */
#define PI_FLAG_DUT_RESET_DONE   4u

/* =========================================================================
 * TRIGGERS  (indices 256..511)
 * One-direction, self-clearing: setter writes 1; getter polls then writes 0.
 * ========================================================================= */

/* C→SV: C is ready to receive the next data beat from the testbench */
#define PI_TRIG_C_READY         256u

/* C→SV: C has completed its current transmit operation */
#define PI_TRIG_TX_DONE         257u

/* SV→C: testbench has a new command/instruction ready for C */
#define PI_TRIG_CMD_READY       258u

/* =========================================================================
 * MAILBOXES  (indices 512..767)
 * One-direction, one-element deep, 64-bit data.
 * PUT: write data, then write 1 to status.
 * GET: poll status until valid, read data, write 0 to status.
 * ========================================================================= */

/* SV→C: testbench sends configuration parameters before the test starts.
          Encoding: bits[31:16]=baud_divisor  bits[15:0]=packet_length    */
#define PI_MB_CFG_PARAMS        512u

/* C→SV: C sends the expected CRC-32 of a transmitted packet for the SV
          scoreboard to verify against the actual output stream.           */
#define PI_MB_TX_CRC            513u

/* SV→C: testbench sends one byte of an expected receive stream.
          C reads this and compares with the byte received from the DUT.   */
#define PI_MB_RX_EXPECT_BYTE    514u

/* C→SV: C reports the measured transfer latency (bus cycles) for the SV
          performance monitor to log.                                       */
#define PI_MB_LATENCY_REPORT    515u

/* SV→C: testbench sends a 64-bit error injection descriptor.
          bits[63:32]=address  bits[31:0]=corrupt_mask                     */
#define PI_MB_ERR_INJECT        516u

#endif /* PI_COMM_CFG_H */
