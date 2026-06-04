/* SPDX-License-Identifier: Apache-2.0 */
/* Copyright 2026 thcoura */
/*
 * pi_isr.h — Interrupt Service Routine installation macros
 *
 * PI_INSTALL_ISR / PI_UNINSTALL_ISR manage a table of C function pointers
 * that the low-level interrupt dispatcher calls.  The default handler for
 * every uninstalled vector writes a fatal exit code to PI_COMM_EXIT
 * (signalling the SV testbench to call $finish) then calls exit().
 */

#ifndef PI_ISR_H
#define PI_ISR_H

#include "pi_types.h"
#include "pi_comm_map.h"
#include "pi_util_internal.h"
#include <stdio.h>

#ifndef PI_TOTAL_INTERRUPTS
#define PI_TOTAL_INTERRUPTS  64u
#endif

#ifdef PI_CAPI_IMPLEMENTATION
void (* volatile pi__isr_table[PI_TOTAL_INTERRUPTS])(void);
#else
extern void (* volatile pi__isr_table[PI_TOTAL_INTERRUPTS])(void);
#endif

/* =========================================================================
 * Default handler — called for any uninstalled interrupt vector.
 * Writes fatal exit code to PI_COMM_EXIT, then calls exit().
 * ========================================================================= */
static inline void pi__default_isr(void) {
    pi__print_sep();
    fprintf(stderr,
        "[PI API FATAL] UNEXPECTED INTERRUPT — no handler installed\n"
        "  An interrupt fired for a vector that has no user ISR.\n"
        "  This is treated as a fatal error.  Investigate:\n"
        "  (a) A hardware block fired an unanticipated interrupt.\n"
        "  (b) The interrupt vector table was corrupted by a wild pointer.\n"
        "  (c) PI_UNINSTALL_ISR was not called after the expected interrupt.\n"
        "  Install a handler with PI_INSTALL_ISR before the triggering op.\n");
    pi__print_sep();
    fflush(stderr);
    pi__exit_code |= PI_EXIT_CODE_UNINT;
    pi__sim_end((uint8_t)(pi__exit_code | (pi__error_count & 0x0Fu)));
}

/* =========================================================================
 * PI_ISR_INIT() — call from crt0 before main()
 * ========================================================================= */
#define PI_ISR_INIT() \
    do { \
        unsigned pi__iv; \
        for (pi__iv = 0; pi__iv < PI_TOTAL_INTERRUPTS; pi__iv++) \
            pi__isr_table[pi__iv] = pi__default_isr; \
    } while(0)

/* =========================================================================
 * PI_INSTALL_ISR(vec, func)
 * ========================================================================= */
#define PI_INSTALL_ISR(vec, func) \
    do { \
        if ((unsigned)(vec) >= (unsigned)PI_TOTAL_INTERRUPTS) { \
            pi__print_sep(); \
            fprintf(stderr, \
                "[PI API ERROR] PI_INSTALL_ISR: vector %u out of range " \
                "(max %u).\n  Ignored to prevent buffer overrun.\n" \
                "  %s:%d  '%s'\n", \
                (unsigned)(vec), \
                (unsigned)(PI_TOTAL_INTERRUPTS - 1u), \
                __FILE__, __LINE__, __func__); \
            pi__print_sep(); \
            fflush(stderr); \
            pi__increment_error(); \
        } else { \
            pi__isr_table[(unsigned)(vec)] = (func); \
        } \
    } while(0)

/* =========================================================================
 * PI_UNINSTALL_ISR(vec)
 * ========================================================================= */
#define PI_UNINSTALL_ISR(vec) \
    do { \
        if ((unsigned)(vec) >= (unsigned)PI_TOTAL_INTERRUPTS) { \
            pi__print_sep(); \
            fprintf(stderr, \
                "[PI API ERROR] PI_UNINSTALL_ISR: vector %u out of range " \
                "(max %u).\n  Ignored.\n  %s:%d\n", \
                (unsigned)(vec), \
                (unsigned)(PI_TOTAL_INTERRUPTS - 1u), \
                __FILE__, __LINE__); \
            pi__print_sep(); \
            fflush(stderr); \
            pi__increment_error(); \
        } else { \
            pi__isr_table[(unsigned)(vec)] = pi__default_isr; \
        } \
    } while(0)

#endif /* PI_ISR_H */
