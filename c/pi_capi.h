/* SPDX-License-Identifier: Apache-2.0 */
/* Copyright 2026 thcoura */
/*
 * pi_capi.h — Master include for the PI C/SV Verification API
 *
 * Include this single header in every C stimulus file.
 *
 * In exactly ONE translation unit define PI_CAPI_IMPLEMENTATION before
 * including this header to instantiate the global state variables:
 *
 *     #define PI_CAPI_IMPLEMENTATION
 *     #include "pi_capi.h"
 *
 * All other translation units include it without the define:
 *
 *     #include "pi_capi.h"
 *
 * The "PI" prefix stands for "Programmable Interface".
 *
 * There is no PI_SIM_MODE or DPI-C dependency.  Communication with the SV
 * testbench is entirely through volatile reads/writes to the PI testbench
 * communication slave (pi_comm_slave.sv) at the address window defined in
 * pi_comm_map.h.  The same binary runs under any IEEE 1800-compliant
 * simulator and on bare-metal / emulation targets.
 *
 * Shutdown sequence
 * ─────────────────
 * PI_CAPI_SHUTDOWN(ret) reads the SV-side error count from PI_COMM_SVERR,
 * combines it with the C-side error count and the user return value, then
 * writes the final exit code to PI_COMM_EXIT.  The SV pi_tb_top module
 * monitors PI_COMM_EXIT and calls $finish for an orderly simulation end.
 */

#ifndef PI_CAPI_H
#define PI_CAPI_H

#include "pi_types.h"
#include "pi_pragma.h"
#include "pi_comm_map.h"
#include "pi_util_internal.h"
#include "pi_msg.h"
#include "pi_delay.h"
#include "pi_rand.h"
#include "pi_ahb.h"
#include "pi_apb.h"
#include "pi_axi.h"
#include "pi_axi4.h"
#include "pi_axi4s.h"
#include "pi_ace.h"
#include "pi_comm.h"
#include "pi_isr.h"

/* =========================================================================
 * PI_FAIL_STATUS() — non-zero if the last macro detected a fault
 * PI_ERROR_COUNT() — total C-side errors accumulated
 * ========================================================================= */
#define PI_FAIL_STATUS()   (pi__fail_status)
#define PI_ERROR_COUNT()   ((unsigned)pi__error_count)

/* =========================================================================
 * PI_CAPI_STARTUP()
 * Call from crt0 before main().  Initialises all global state.
 * ========================================================================= */
#define PI_CAPI_STARTUP() \
    do { \
        pi__error_count = 0; \
        pi__fail_status = 0; \
        pi__exit_code   = 0; \
        PI_ISR_INIT(); \
    } while(0)

/* =========================================================================
 * PI_SEQUENCE_SEND(sequencer, sequence)  —  UVM sequence launch (non-blocking)
 * PI_SEQUENCE_DO(sequencer, sequence)    —  UVM sequence launch (blocking)
 *
 * These macros launch UVM sequences from C-side stimulus.
 * They require a UVM harness with a sequence bridge that connects C-side
 * sequence[_item] type names to SV-side uvm_sequence_base instances.
 *
 * In a pure C environment without a UVM bridge, these macros emit a warning
 * and do nothing.  A UVM bridge can be implemented by overriding the weak
 * pi__seq_send_impl / pi__seq_do_impl functions with implementations that
 * write the sequencer and sequence names to a mailbox or trigger read by
 * the SV testbench's sequence launcher.
 * ========================================================================= */
#ifndef PI_SEQUENCE_WEAK
#  if defined(__GNUC__) || defined(__clang__)
#    define PI_SEQUENCE_WEAK  __attribute__((weak))
#  else
#    define PI_SEQUENCE_WEAK
#  endif
#endif

static inline void pi__seq_send_impl(str_t sequencer, str_t sequence)
    PI_SEQUENCE_WEAK;
static inline void pi__seq_send_impl(str_t sequencer, str_t sequence) {
    (void)sequencer; (void)sequence;
    fprintf(stderr,
        "[PI WARN ] PI_SEQUENCE_SEND: UVM sequence bridge not linked.\n"
        "  Sequencer '%s', Sequence '%s'\n"
        "  No sequence launched.  To enable, link a pi__seq_send_impl that\n"
        "  communicates with your UVM testbench via mailbox or trigger.\n"
        "  (%s:%d %s)\n",
        sequencer, sequence, __FILE__, __LINE__, __func__);
    fflush(stderr);
}

static inline void pi__seq_do_impl(str_t sequencer, str_t sequence)
    PI_SEQUENCE_WEAK;
static inline void pi__seq_do_impl(str_t sequencer, str_t sequence) {
    (void)sequencer; (void)sequence;
    fprintf(stderr,
        "[PI WARN ] PI_SEQUENCE_DO: UVM sequence bridge not linked.\n"
        "  Sequencer '%s', Sequence '%s'\n"
        "  No sequence launched.  To enable, link a pi__seq_do_impl that\n"
        "  communicates with your UVM testbench via mailbox or trigger.\n"
        "  (%s:%d %s)\n",
        sequencer, sequence, __FILE__, __LINE__, __func__);
    fflush(stderr);
}

#define PI_SEQUENCE_SEND(sequencer, sequence) \
    do { pi__seq_send_impl((sequencer), (sequence)); } while(0)

#define PI_SEQUENCE_DO(sequencer, sequence) \
    do { pi__seq_do_impl((sequencer), (sequence)); } while(0)

/* =========================================================================
 * PI_CAPI_SHUTDOWN(main_return_value)
 * Call from crt0 after main() returns.
 *
 * 1. Read SV_ERR_COUNT from the communication slave — the SV protocol
 *    checkers and WCK monitors increment this whenever $error fires.
 * 2. Compute the final exit code:
 *      top nibble  = user exit reason (pi__exit_code)
 *      bottom nibble = saturated combined C+SV error count (max 15)
 * 3. Write to PI_COMM_EXIT — SV pi_tb_top sees this and calls $finish.
 * 4. Call exit() as a fallback.
 * ========================================================================= */
#define PI_CAPI_SHUTDOWN(main_ret) \
    do { \
        uint32_t pi__sv_errs  = (uint32_t)PI_COMM_SVERR; \
        uint32_t pi__total    = (uint32_t)pi__error_count + pi__sv_errs \
                                + (uint32_t)((main_ret) & 0x0Fu); \
        if (pi__total > 15u) pi__total = 15u; \
        uint8_t pi__final = (uint8_t)(pi__exit_code | (uint8_t)pi__total); \
        pi__sim_end(pi__final); \
    } while(0)

#endif /* PI_CAPI_H */
