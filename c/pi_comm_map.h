/* SPDX-License-Identifier: Apache-2.0 */
/* Copyright 2026 thcoura */
/*
 * pi_comm_map.h — Memory map for the PI testbench communication slave
 *
 * All C↔SV testbench communication is performed through ordinary volatile
 * reads and writes to this reserved address window.  The SV module
 * pi_comm_slave.sv responds to accesses in this range and implements the
 * flag / trigger / mailbox semantics entirely in SystemVerilog.
 *
 * The "PI" prefix stands for "Programmable Interface".
 *
 * WHY MEMORY-MAPPED INSTEAD OF DPI-C
 * ────────────────────────────────────
 * DPI-C blocking tasks (export "DPI-C" task) have subtly different
 * scheduling semantics across VCS, Questa, and Xcelium, particularly when
 * the blocking task polls a package variable set by a separate SV module.
 * Memory-mapped volatile accesses contain no simulator-specific behaviour:
 * they are plain C loads and stores that produce standard bus transactions,
 * observed by the SV communication slave exactly as any register access
 * would be.  The same binary runs in simulation, on emulation, and on a
 * tester by pointing PI_COMM_BASE at the appropriate hardware resource.
 *
 * ADDRESS MAP  (all offsets from PI_COMM_BASE)
 * ─────────────────────────────────────────────
 * Offset      Size        Resource
 * 0x0000+n*4  4 B × 256   FLAG[n]         n = 0 .. 255
 * 0x0400+n*4  4 B × 256   TRIGGER[n]      n = 0 .. 255
 * 0x0800+n*8  4 B × 256   MAILBOX_LO[n]   n = 0 .. 255  (bits [31:0])
 * 0x0804+n*8  4 B × 256   MAILBOX_HI[n]   n = 0 .. 255  (bits [63:32])
 * 0x1000+n*4  4 B × 256   MAILBOX_STAT[n] n = 0 .. 255  bit[0]=valid
 * 0x1400      4 B          EXIT_CODE       C writes to end simulation
 * 0x1404      4 B          SV_ERR_COUNT    C reads SV-detected error count
 * 0x1500+n*4  4 B × 64    BARRIER_THRESH[n]  n = 0 .. 63   set threshold
 * 0x1600+n*4  4 B × 64    BARRIER_ENTER[n]   n = 0 .. 63   C writes 1 on arrival
 * 0x1700+n*4  4 B × 64    BARRIER_RELEASE[n] n = 0 .. 63   C polls for release
 *
 * FLAG register protocol
 *   Write 0x00000001 : set flag   (signal to the other domain)
 *   Write 0x00000000 : clear flag
 *   Read             : current value (0 or 1)
 *
 * TRIGGER register protocol
 *   Write 0x00000001 : fire trigger  (setter side)
 *   Read             : pending value; getter reads to detect, then writes 0
 *   Write 0x00000000 : consume trigger (getter side, after detecting)
 *
 * MAILBOX protocol  (put side)
 *   1. Write data to MAILBOX_LO[n] (and MAILBOX_HI[n] for 64-bit)
 *   2. Write 0x00000001 to MAILBOX_STAT[n]  → signals data is valid
 *
 * MAILBOX protocol  (get side — polling)
 *   1. Read MAILBOX_STAT[n] until bit[0] == 1
 *   2. Read MAILBOX_LO[n] (and MAILBOX_HI[n] for 64-bit)
 *   3. Write 0x00000000 to MAILBOX_STAT[n] → consumes the mailbox
 *
 * EXIT_CODE register
 *   C writes the 8-bit exit code (zero-extended to 32 bits).
 *   The SV pi_tb_top module monitors this register and calls $finish when
 *   the value is written.  The exit code is 0x00 for PASS, non-zero for FAIL.
 *
 * SV_ERR_COUNT register
 *   The SV side increments this register each time a protocol checker or
 *   WCK monitor calls $error.  C reads it at shutdown (PI_CAPI_SHUTDOWN) to
 *   merge the SV error count into the final exit code.
 *
 * Override PI_COMM_BASE at compile time if your address map requires it:
 *   -DPI_COMM_BASE=0xE000_0000u
 */

#ifndef PI_COMM_MAP_H
#define PI_COMM_MAP_H

#include <stdint.h>

/* -------------------------------------------------------------------------
 * Base address of the PI testbench communication slave.
 * Default: 0xFFFF_0000.  Must be 4 KB-aligned and must not overlap with
 * any real DUT address range.
 * ------------------------------------------------------------------------- */
#ifndef PI_COMM_BASE
#  define PI_COMM_BASE  0xFFFF0000u
#endif

/* -------------------------------------------------------------------------
 * Sub-region base addresses
 * ------------------------------------------------------------------------- */
#define PI_COMM_FLAG_BASE    ((uint32_t)(PI_COMM_BASE) + 0x0000u)
#define PI_COMM_TRIG_BASE    ((uint32_t)(PI_COMM_BASE) + 0x0400u)
#define PI_COMM_MB_LO_BASE   ((uint32_t)(PI_COMM_BASE) + 0x0800u)
#define PI_COMM_MB_HI_BASE   ((uint32_t)(PI_COMM_BASE) + 0x0804u)
#define PI_COMM_MB_ST_BASE   ((uint32_t)(PI_COMM_BASE) + 0x1000u)
#define PI_COMM_EXIT_ADDR    ((uint32_t)(PI_COMM_BASE) + 0x1400u)
#define PI_COMM_SVERR_ADDR   ((uint32_t)(PI_COMM_BASE) + 0x1404u)

/* -------------------------------------------------------------------------
 * Per-entry volatile register accessors
 * ------------------------------------------------------------------------- */
#define PI_COMM_FLAG(n)    (*(volatile uint32_t*)(PI_COMM_FLAG_BASE  + (uint32_t)(n) * 4u))
#define PI_COMM_TRIG(n)    (*(volatile uint32_t*)(PI_COMM_TRIG_BASE  + (uint32_t)(n) * 4u))
#define PI_COMM_MB_LO(n)   (*(volatile uint32_t*)(PI_COMM_MB_LO_BASE + (uint32_t)(n) * 8u))
#define PI_COMM_MB_HI(n)   (*(volatile uint32_t*)(PI_COMM_MB_HI_BASE + (uint32_t)(n) * 8u))
#define PI_COMM_MB_ST(n)   (*(volatile uint32_t*)(PI_COMM_MB_ST_BASE + (uint32_t)(n) * 4u))
#define PI_COMM_EXIT       (*(volatile uint32_t*)(PI_COMM_EXIT_ADDR))
#define PI_COMM_SVERR      (*(volatile uint32_t*)(PI_COMM_SVERR_ADDR))

/* -------------------------------------------------------------------------
 * Barrier register accessors  (n = 0 .. PI_COMM_NUM_BARRIERS-1)
 *
 * BARRIER_THRESH[n] — Write-only from C.  Sets the number of threads
 *   that must rendezvous at this barrier before all are released.
 *   Write 0 to disable (release all waiters immediately).
 *
 * BARRIER_ENTER[n] — Write-only from C.  C writes 1 to signal arrival
 *   at the barrier.  The SV slave counts entries and compares against
 *   the threshold.  If count == threshold, BARRIER_RELEASE is set to 1.
 *
 * BARRIER_RELEASE[n] — Read-only from C.  C polls this bit until it
 *   becomes 1 (all threads have arrived).  The SV slave automatically
 *   resets the count and RELEASE bit after all arriving threads have
 *   read the release (tracked by a read-counter).
 * ------------------------------------------------------------------------- */
#define PI_COMM_BARR_THRESH_BASE  ((uint32_t)(PI_COMM_BASE) + 0x1500u)
#define PI_COMM_BARR_ENTER_BASE   ((uint32_t)(PI_COMM_BASE) + 0x1600u)
#define PI_COMM_BARR_RELEASE_BASE ((uint32_t)(PI_COMM_BASE) + 0x1700u)

#define PI_COMM_BARR_THRESH(n) \
    (*(volatile uint32_t*)(PI_COMM_BARR_THRESH_BASE + (uint32_t)(n) * 4u))
#define PI_COMM_BARR_ENTER(n) \
    (*(volatile uint32_t*)(PI_COMM_BARR_ENTER_BASE  + (uint32_t)(n) * 4u))
#define PI_COMM_BARR_RELEASE(n) \
    (*(volatile uint32_t*)(PI_COMM_BARR_RELEASE_BASE+ (uint32_t)(n) * 4u))

#define PI_COMM_NUM_BARRIERS  64u

/* -------------------------------------------------------------------------
 * Total address space occupied by the communication slave:
 * 0xFFFF_0000 – 0xFFFF_17FF  (6 KB)
 * The WCK monitors are parameterised with COMM_BASE and COMM_SIZE so they
 * can exclude this range from their write-tracking logic.
 * ------------------------------------------------------------------------- */
#define PI_COMM_SIZE  0x1800u

#endif /* PI_COMM_MAP_H */
