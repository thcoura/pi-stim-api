/* SPDX-License-Identifier: Apache-2.0 */
/* Copyright 2026 thcoura */
/*
 * pi_comm.h — Testbench communication macros (Flags, Triggers, Mailboxes,
 *             Barriers)
 *
 * All operations are implemented as plain volatile reads and writes to the
 * PI testbench communication slave address window defined in pi_comm_map.h.
 * There is no DPI-C, no simulator-specific API, and no conditional
 * compilation.  The same C binary works identically under VCS, Questa,
 * Xcelium, and on emulation/FPGA targets where the communication slave is
 * mapped to a real hardware register block.
 *
 * The "PI" prefix stands for "Programmable Interface".
 *
 * Direction conventions
 * ─────────────────────
 *  C → SV : C writes (set/fire/put);  SV polls or waits via event
 *  SV → C : SV writes internally;    C polls by reading
 *
 * Each flag, trigger, or mailbox index must be used in one direction only.
 * Do not have both domains set the same flag; define separate indices for
 * each direction.
 */

#ifndef PI_COMM_H
#define PI_COMM_H

#include "pi_types.h"
#include "pi_comm_map.h"
#include <stdio.h>

/* =========================================================================
 * FLAG OPERATIONS
 *
 * Flags are sticky: a set flag remains set until explicitly cleared.
 * A flag index must be used in one direction only — one domain writes,
 * the other reads.
 * ========================================================================= */

/*
 * PI_FLAG_SET(flag_number)
 * Set flag flag_number (write 1).  Non-blocking.
 * The flag is guaranteed to be set when this macro returns.
 */
#define PI_FLAG_SET(n) \
    do { PI_COMM_FLAG(n) = 1u; } while(0)

/*
 * PI_FLAG_CLEAR(flag_number)
 * Clear flag flag_number (write 0).  Non-blocking.
 * The flag is guaranteed to be clear when this macro returns.
 */
#define PI_FLAG_CLEAR(n) \
    do { PI_COMM_FLAG(n) = 0u; } while(0)

/*
 * PI_FLAG_CHECK(flag_number, flag_state_var)
 * Read the current state of flag flag_number into flag_state_var (uint8_t).
 * Non-blocking.  Does not modify the flag.
 */
#define PI_FLAG_CHECK(n, var) \
    do { (var) = (uint8_t)(PI_COMM_FLAG(n) & 1u); } while(0)

/*
 * PI_FLAG_WAIT(flag_number, desired_state)
 * Block until the flag equals desired_state (0 or 1).
 * If the flag is already at the desired state the macro returns immediately.
 * Does not modify the flag.
 * Each iteration issues one bus read — no bus cycles are wasted spinning
 * on a local variable; every read crosses the bus to the communication slave
 * so the SV side always sees the correct state.
 */
#define PI_FLAG_WAIT(n, state) \
    do { \
        while ((PI_COMM_FLAG(n) & 1u) != (uint32_t)((state) & 1u)) {} \
    } while(0)

/* =========================================================================
 * TRIGGER OPERATIONS
 *
 * Triggers communicate a point-in-time event.  They are self-clearing:
 * the getter reads until non-zero, then writes zero to consume.
 * A trigger index must be used in one direction only.
 * ========================================================================= */

/*
 * PI_TRIGGER_SET(trigger_number)
 * Fire trigger trigger_number (write 1).  Non-blocking.
 * The trigger remains pending until the other domain consumes it.
 */
#define PI_TRIGGER_SET(n) \
    do { PI_COMM_TRIG(n) = 1u; } while(0)

/*
 * PI_TRIGGER_GET(trigger_number)
 * Block until trigger trigger_number is fired, then consume it.
 * The macro polls the trigger register and writes zero to clear once
 * it detects the trigger is pending.
 */
#define PI_TRIGGER_GET(n) \
    do { \
        while ((PI_COMM_TRIG(n) & 1u) == 0u) {} \
        PI_COMM_TRIG(n) = 0u; \
    } while(0)

/* =========================================================================
 * MAILBOX OPERATIONS
 *
 * Mailboxes carry data with timing.  One element deep: a new put overwrites
 * old unread data.  A mailbox index must be used in one direction only.
 *
 * PUT protocol  (non-blocking):
 *   1. Write data into MAILBOX_LO / MAILBOX_HI
 *   2. Write 1 to MAILBOX_STAT  → marks data valid
 *
 * GET protocol  (blocking):
 *   1. Poll MAILBOX_STAT until bit[0] == 1
 *   2. Read MAILBOX_LO / MAILBOX_HI
 *   3. Write 0 to MAILBOX_STAT  → consumes the entry
 * ========================================================================= */

#define PI_MB_PUT8(n, data) \
    do { \
        PI_COMM_MB_LO(n) = (uint32_t)(uint8_t)(data); \
        PI_COMM_MB_ST(n) = 1u; \
    } while(0)

#define PI_MB_PUT16(n, data) \
    do { \
        PI_COMM_MB_LO(n) = (uint32_t)(uint16_t)(data); \
        PI_COMM_MB_ST(n) = 1u; \
    } while(0)

#define PI_MB_PUT32(n, data) \
    do { \
        PI_COMM_MB_LO(n) = (uint32_t)(data); \
        PI_COMM_MB_ST(n) = 1u; \
    } while(0)

#define PI_MB_PUT64(n, data) \
    do { \
        PI_COMM_MB_LO(n) = (uint32_t)((uint64_t)(data) & 0xFFFFFFFFu); \
        PI_COMM_MB_HI(n) = (uint32_t)((uint64_t)(data) >> 32); \
        PI_COMM_MB_ST(n) = 1u; \
    } while(0)

#define PI_MB_GET8(n, var) \
    do { \
        while ((PI_COMM_MB_ST(n) & 1u) == 0u) {} \
        (var) = (uint8_t)(PI_COMM_MB_LO(n) & 0xFFu); \
        PI_COMM_MB_ST(n) = 0u; \
    } while(0)

#define PI_MB_GET16(n, var) \
    do { \
        while ((PI_COMM_MB_ST(n) & 1u) == 0u) {} \
        (var) = (uint16_t)(PI_COMM_MB_LO(n) & 0xFFFFu); \
        PI_COMM_MB_ST(n) = 0u; \
    } while(0)

#define PI_MB_GET32(n, var) \
    do { \
        while ((PI_COMM_MB_ST(n) & 1u) == 0u) {} \
        (var) = (uint32_t)PI_COMM_MB_LO(n); \
        PI_COMM_MB_ST(n) = 0u; \
    } while(0)

#define PI_MB_GET64(n, var) \
    do { \
        while ((PI_COMM_MB_ST(n) & 1u) == 0u) {} \
        (var) = (uint64_t)PI_COMM_MB_LO(n) | \
                ((uint64_t)PI_COMM_MB_HI(n) << 32); \
        PI_COMM_MB_ST(n) = 0u; \
    } while(0)

/* =========================================================================
 * BARRIER OPERATIONS
 *
 * Barriers synchronise multiple independent threads (e.g., multiple C
 * processors or testbench components).  Each barrier has a threshold:
 * once that many callers have arrived (PI_BARR_WAIT), all are released
 * simultaneously.  The SV communication slave implements the counting
 * and release logic.
 *
 * A barrier index must be in the range 0..PI_COMM_NUM_BARRIERS-1.
 * ========================================================================= */

/*
 * PI_BARR_SET_THRESH(barrier_number, threshold)
 * Set the number of threads that must rendezvous at this barrier before
 * all are released.  threshold=0 immediately releases all current and
 * future waiters.  The threshold persists until changed.
 */
#define PI_BARR_SET_THRESH(n, threshold) \
    do { \
        PI_COMM_BARR_THRESH(n) = (uint32_t)(threshold); \
    } while(0)

/*
 * PI_BARR_WAIT(barrier_number)
 * Block until 'threshold' callers have arrived at this barrier.
 * On return, all callers are released together.
 *
 * Protocol:
 *   1. C writes 1 to BARRIER_ENTER[n]  → SV increments entry count
 *   2. C polls BARRIER_RELEASE[n] until bit[0]==1
 *   3. When SV releases, C exits the wait
 */
#define PI_BARR_WAIT(n) \
    do { \
        PI_COMM_BARR_ENTER(n) = 1u; \
        while ((PI_COMM_BARR_RELEASE(n) & 1u) == 0u) {} \
    } while(0)

/* =========================================================================
 * NAMING ALIASES — alternative spellings
 *
 * The PI_TRIG_PUT / PI_TRIG_GET and PI_MBOX_PUT<N> / PI_MBOX_GET<N> names
 * are provided as aliases that map to the primary PI_TRIGGER_* and PI_MB_*
 * names used throughout this API.
 * ========================================================================= */
#define PI_TRIG_PUT(n)        PI_TRIGGER_SET(n)
#define PI_TRIG_GET(n)        PI_TRIGGER_GET(n)

#define PI_MBOX_PUT8(n, data)  PI_MB_PUT8(n, data)
#define PI_MBOX_PUT16(n, data) PI_MB_PUT16(n, data)
#define PI_MBOX_PUT32(n, data) PI_MB_PUT32(n, data)
#define PI_MBOX_PUT64(n, data) PI_MB_PUT64(n, data)

#define PI_MBOX_GET8(n, var)   PI_MB_GET8(n, var)
#define PI_MBOX_GET16(n, var)  PI_MB_GET16(n, var)
#define PI_MBOX_GET32(n, var)  PI_MB_GET32(n, var)
#define PI_MBOX_GET64(n, var)  PI_MB_GET64(n, var)

#endif /* PI_COMM_H */
