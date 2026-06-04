/* SPDX-License-Identifier: Apache-2.0 */
/* Copyright 2026 thcoura */
/*
 * pi_msg.h — Messaging and utility macros for the PI C/SV API
 *
 * Six severity levels (DEBUG through FATAL) and value-display helpers.
 * All output goes to stderr.  There is no DPI-C layer: the SV protocol
 * checkers and WCK monitors produce their own independent output via
 * $display/$error in the simulator log.  Both logs are correlated by
 * simulation timestamp when reviewing failures.
 *
 * The "PI" prefix stands for "Programmable Interface".
 *
 * FATAL writes the exit code to PI_COMM_EXIT so the SV pi_tb_top module
 * can call $finish for an orderly simulation shutdown.
 */

#ifndef PI_MSG_H
#define PI_MSG_H

#include "pi_types.h"
#include "pi_comm_map.h"
#include "pi_util_internal.h"
#include <stdio.h>
#include <stdlib.h>
#include <inttypes.h>

/* =========================================================================
 * PI_DEBUG(source, comment)
 * ========================================================================= */
#define PI_DEBUG(source, comment) \
    do { \
        fprintf(stderr, "[PI DEBUG][%s] %s  (%s:%d)\n", \
                (source), (comment), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

/* =========================================================================
 * PI_TRACE(source, comment)
 * ========================================================================= */
#define PI_TRACE(source, comment) \
    do { \
        fprintf(stderr, "[PI TRACE][%s] %s  (%s:%d)\n", \
                (source), (comment), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

/* =========================================================================
 * PI_INFO(source, comment)
 * ========================================================================= */
#define PI_INFO(source, comment) \
    do { \
        fprintf(stderr, "[PI INFO ][%s] %s  (%s:%d)\n", \
                (source), (comment), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

/* =========================================================================
 * PI_WARN(source, comment)
 * ========================================================================= */
#define PI_WARN(source, comment) \
    do { \
        pi__print_sep(); \
        fprintf(stderr, \
            "[PI WARN ][%s] %s\n" \
            "  WARNING at %s, line %d, function '%s'\n" \
            "  This condition is suspicious but the simulation continues.\n", \
            (source), (comment), __FILE__, __LINE__, __func__); \
        pi__print_sep(); \
        fflush(stderr); \
    } while(0)

/* =========================================================================
 * PI_ERROR(source, comment)
 * Increments the error counter.  Simulation continues.
 * ========================================================================= */
#define PI_ERROR(source, comment) \
    do { \
        pi__header_line("PI_ERROR", "STIMULUS", \
            "Explicit error reported by stimulus"); \
        fprintf(stderr, \
            "  Source   : %s\n" \
            "  Message  : %s\n", (source), (comment)); \
        pi__location_block(__FILE__, __LINE__, __func__); \
        fprintf(stderr, \
            "  Explanation: The C test code explicitly called PI_ERROR.\n" \
            "  This always represents a definite fault detected by the\n" \
            "  stimulus itself, not by a macro comparison.\n"); \
        pi__footer(); \
        fflush(stderr); \
        pi__increment_error(); \
    } while(0)

/* =========================================================================
 * PI_FATAL(source, comment)
 * Writes exit code to PI_COMM_EXIT, then calls exit().
 * SV pi_tb_top sees the EXIT register written and calls $finish first.
 * ========================================================================= */
#define PI_FATAL(source, comment) \
    do { \
        pi__print_sep(); \
        fprintf(stderr, \
            "[PI FATAL][%s] SIMULATION ABORTED\n" \
            "  Message : %s\n", (source), (comment)); \
        pi__location_block(__FILE__, __LINE__, __func__); \
        fprintf(stderr, \
            "  All %u previously accumulated errors are also recorded.\n" \
            "  Exit code: 0x%02X\n", \
            (unsigned)pi__error_count, \
            (unsigned)(PI_EXIT_CODE_FATAL | (pi__error_count & 0x0Fu))); \
        pi__print_sep(); \
        fflush(stderr); \
        pi__exit_code |= PI_EXIT_CODE_FATAL; \
        pi__sim_end((uint8_t)(pi__exit_code | (pi__error_count & 0x0Fu))); \
    } while(0)

/* =========================================================================
 * Value display macros — output at TRACE level
 * ========================================================================= */
#define PI_SHOW8(source, comment, value) \
    do { \
        fprintf(stderr, "[PI TRACE][%s] %s = 0x%02" PRIX8 "  (%s:%d)\n", \
                (source), (comment), (uint8_t)(value), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_SHOW16(source, comment, value) \
    do { \
        fprintf(stderr, "[PI TRACE][%s] %s = 0x%04" PRIX16 "  (%s:%d)\n", \
                (source), (comment), (uint16_t)(value), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_SHOW32(source, comment, value) \
    do { \
        fprintf(stderr, "[PI TRACE][%s] %s = 0x%08" PRIX32 "  (%s:%d)\n", \
                (source), (comment), (uint32_t)(value), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_SHOW64(source, comment, value) \
    do { \
        fprintf(stderr, "[PI TRACE][%s] %s = 0x%016" PRIX64 "  (%s:%d)\n", \
                (source), (comment), (uint64_t)(value), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_SHOWA(source, comment, value) \
    do { \
        fprintf(stderr, "[PI TRACE][%s] %s = 0x%0*" PRIX64 "  (%s:%d)\n", \
                (source), (comment), \
                (int)(sizeof(pi_addr_t)*2), (uint64_t)(pi_addr_t)(value), \
                __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

/* =========================================================================
 * PI_SET_EXIT_CODE — set custom top-nibble exit reason
 * ========================================================================= */
#define PI_SET_EXIT_CODE(code) \
    do { pi__exit_code = (uint8_t)((code) & 0xF0u); } while(0)

/* =========================================================================
 * IDENTIFIER-PREFIXED MESSAGING — PI_ID_<SEVERITY>(id, msg)
 *
 * Separate the message identifier (id) from the message text (msg).
 * The id is typically a short tag such as a module or thread name.
 * These macros mirror the simple PI_<SEV> variants but use a separate
 * id field instead of embedding the source in the message string.
 * ========================================================================= */
#define PI_ID_DEBUG(id, msg) \
    do { \
        fprintf(stderr, "[PI DEBUG][%s] %s  (%s:%d)\n", \
                (id), (msg), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_ID_TRACE(id, msg) \
    do { \
        fprintf(stderr, "[PI TRACE][%s] %s  (%s:%d)\n", \
                (id), (msg), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_ID_INFO(id, msg) \
    do { \
        fprintf(stderr, "[PI INFO ][%s] %s  (%s:%d)\n", \
                (id), (msg), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_ID_WARN(id, msg) \
    do { \
        pi__print_sep(); \
        fprintf(stderr, \
            "[PI WARN ][%s] %s\n" \
            "  WARNING at %s, line %d, function '%s'\n" \
            "  This condition is suspicious but the simulation continues.\n", \
            (id), (msg), __FILE__, __LINE__, __func__); \
        pi__print_sep(); \
        fflush(stderr); \
    } while(0)

#define PI_ID_ERROR(id, msg) \
    do { \
        pi__header_line("PI_ERROR", "STIMULUS", \
            "Explicit error reported by stimulus"); \
        fprintf(stderr, \
            "  Source   : %s\n" \
            "  Message  : %s\n", (id), (msg)); \
        pi__location_block(__FILE__, __LINE__, __func__); \
        fprintf(stderr, \
            "  Explanation: The C test code explicitly called PI_ID_ERROR.\n" \
            "  This always represents a definite fault detected by the\n" \
            "  stimulus itself, not by a macro comparison.\n"); \
        pi__footer(); \
        fflush(stderr); \
        pi__increment_error(); \
    } while(0)

#define PI_ID_FATAL(id, msg) \
    do { \
        pi__print_sep(); \
        fprintf(stderr, \
            "[PI FATAL][%s] SIMULATION ABORTED\n" \
            "  Message : %s\n", (id), (msg)); \
        pi__location_block(__FILE__, __LINE__, __func__); \
        fprintf(stderr, \
            "  All %u previously accumulated errors are also recorded.\n" \
            "  Exit code: 0x%02X\n", \
            (unsigned)pi__error_count, \
            (unsigned)(PI_EXIT_CODE_FATAL | (pi__error_count & 0x0Fu))); \
        pi__print_sep(); \
        fflush(stderr); \
        pi__exit_code |= PI_EXIT_CODE_FATAL; \
        pi__sim_end((uint8_t)(pi__exit_code | (pi__error_count & 0x0Fu))); \
    } while(0)

/* =========================================================================
 * VALUE-APPENDING MESSAGING — PI_<SEVERITY><N>(msg, value)
 *
 * Append a formatted value to the message.  N ∈ {8, 16, 32, 64}.
 * These macros are defined for all six severity levels.
 *
 * For ERROR and FATAL variants, the error counter is incremented
 * (ERROR) or the simulation is terminated (FATAL) just as with the
 * base macros.
 * ========================================================================= */

/* ----- DEBUG<N> ------------------------------------------------------------- */
#define PI_DEBUG8(msg, value) \
    do { \
        fprintf(stderr, "[PI DEBUG] %s = 0x%02" PRIX8 "  (%s:%d)\n", \
                (msg), (uint8_t)(value), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_DEBUG16(msg, value) \
    do { \
        fprintf(stderr, "[PI DEBUG] %s = 0x%04" PRIX16 "  (%s:%d)\n", \
                (msg), (uint16_t)(value), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_DEBUG32(msg, value) \
    do { \
        fprintf(stderr, "[PI DEBUG] %s = 0x%08" PRIX32 "  (%s:%d)\n", \
                (msg), (uint32_t)(value), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_DEBUG64(msg, value) \
    do { \
        fprintf(stderr, "[PI DEBUG] %s = 0x%016" PRIX64 "  (%s:%d)\n", \
                (msg), (uint64_t)(value), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

/* ----- TRACE<N> ------------------------------------------------------------- */
#define PI_TRACE8(msg, value) \
    do { \
        fprintf(stderr, "[PI TRACE] %s = 0x%02" PRIX8 "  (%s:%d)\n", \
                (msg), (uint8_t)(value), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_TRACE16(msg, value) \
    do { \
        fprintf(stderr, "[PI TRACE] %s = 0x%04" PRIX16 "  (%s:%d)\n", \
                (msg), (uint16_t)(value), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_TRACE32(msg, value) \
    do { \
        fprintf(stderr, "[PI TRACE] %s = 0x%08" PRIX32 "  (%s:%d)\n", \
                (msg), (uint32_t)(value), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_TRACE64(msg, value) \
    do { \
        fprintf(stderr, "[PI TRACE] %s = 0x%016" PRIX64 "  (%s:%d)\n", \
                (msg), (uint64_t)(value), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

/* ----- INFO<N> -------------------------------------------------------------- */
#define PI_INFO8(msg, value) \
    do { \
        fprintf(stderr, "[PI INFO ] %s = 0x%02" PRIX8 "  (%s:%d)\n", \
                (msg), (uint8_t)(value), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_INFO16(msg, value) \
    do { \
        fprintf(stderr, "[PI INFO ] %s = 0x%04" PRIX16 "  (%s:%d)\n", \
                (msg), (uint16_t)(value), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_INFO32(msg, value) \
    do { \
        fprintf(stderr, "[PI INFO ] %s = 0x%08" PRIX32 "  (%s:%d)\n", \
                (msg), (uint32_t)(value), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_INFO64(msg, value) \
    do { \
        fprintf(stderr, "[PI INFO ] %s = 0x%016" PRIX64 "  (%s:%d)\n", \
                (msg), (uint64_t)(value), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

/* ----- WARN<N> -------------------------------------------------------------- */
#define PI_WARN8(msg, value) \
    do { \
        pi__print_sep(); \
        fprintf(stderr, \
            "[PI WARN ] %s = 0x%02" PRIX8 "\n" \
            "  WARNING at %s, line %d, function '%s'\n" \
            "  This condition is suspicious but the simulation continues.\n", \
            (msg), (uint8_t)(value), __FILE__, __LINE__, __func__); \
        pi__print_sep(); \
        fflush(stderr); \
    } while(0)

#define PI_WARN16(msg, value) \
    do { \
        pi__print_sep(); \
        fprintf(stderr, \
            "[PI WARN ] %s = 0x%04" PRIX16 "\n" \
            "  WARNING at %s, line %d, function '%s'\n" \
            "  This condition is suspicious but the simulation continues.\n", \
            (msg), (uint16_t)(value), __FILE__, __LINE__, __func__); \
        pi__print_sep(); \
        fflush(stderr); \
    } while(0)

#define PI_WARN32(msg, value) \
    do { \
        pi__print_sep(); \
        fprintf(stderr, \
            "[PI WARN ] %s = 0x%08" PRIX32 "\n" \
            "  WARNING at %s, line %d, function '%s'\n" \
            "  This condition is suspicious but the simulation continues.\n", \
            (msg), (uint32_t)(value), __FILE__, __LINE__, __func__); \
        pi__print_sep(); \
        fflush(stderr); \
    } while(0)

#define PI_WARN64(msg, value) \
    do { \
        pi__print_sep(); \
        fprintf(stderr, \
            "[PI WARN ] %s = 0x%016" PRIX64 "\n" \
            "  WARNING at %s, line %d, function '%s'\n" \
            "  This condition is suspicious but the simulation continues.\n", \
            (msg), (uint64_t)(value), __FILE__, __LINE__, __func__); \
        pi__print_sep(); \
        fflush(stderr); \
    } while(0)

/* ----- ERROR<N> (increments error counter) --------------------------------- */
#define PI_ERROR8(msg, value) \
    do { \
        pi__header_line("PI_ERROR", "STIMULUS", "Explicit error reported by stimulus"); \
        fprintf(stderr, \
            "  Message  : %s = 0x%02" PRIX8 "\n", (msg), (uint8_t)(value)); \
        pi__location_block(__FILE__, __LINE__, __func__); \
        pi__footer(); \
        fflush(stderr); \
        pi__increment_error(); \
    } while(0)

#define PI_ERROR16(msg, value) \
    do { \
        pi__header_line("PI_ERROR", "STIMULUS", "Explicit error reported by stimulus"); \
        fprintf(stderr, \
            "  Message  : %s = 0x%04" PRIX16 "\n", (msg), (uint16_t)(value)); \
        pi__location_block(__FILE__, __LINE__, __func__); \
        pi__footer(); \
        fflush(stderr); \
        pi__increment_error(); \
    } while(0)

#define PI_ERROR32(msg, value) \
    do { \
        pi__header_line("PI_ERROR", "STIMULUS", "Explicit error reported by stimulus"); \
        fprintf(stderr, \
            "  Message  : %s = 0x%08" PRIX32 "\n", (msg), (uint32_t)(value)); \
        pi__location_block(__FILE__, __LINE__, __func__); \
        pi__footer(); \
        fflush(stderr); \
        pi__increment_error(); \
    } while(0)

#define PI_ERROR64(msg, value) \
    do { \
        pi__header_line("PI_ERROR", "STIMULUS", "Explicit error reported by stimulus"); \
        fprintf(stderr, \
            "  Message  : %s = 0x%016" PRIX64 "\n", (msg), (uint64_t)(value)); \
        pi__location_block(__FILE__, __LINE__, __func__); \
        pi__footer(); \
        fflush(stderr); \
        pi__increment_error(); \
    } while(0)

/* ----- FATAL<N> (terminates simulation) ------------------------------------ */
#define PI_FATAL8(msg, value) \
    do { \
        pi__print_sep(); \
        fprintf(stderr, \
            "[PI FATAL] SIMULATION ABORTED\n" \
            "  Message : %s = 0x%02" PRIX8 "\n", \
            (msg), (uint8_t)(value)); \
        pi__location_block(__FILE__, __LINE__, __func__); \
        fprintf(stderr, \
            "  Exit code: 0x%02X\n", \
            (unsigned)(PI_EXIT_CODE_FATAL | (pi__error_count & 0x0Fu))); \
        pi__print_sep(); \
        fflush(stderr); \
        pi__exit_code |= PI_EXIT_CODE_FATAL; \
        pi__sim_end((uint8_t)(pi__exit_code | (pi__error_count & 0x0Fu))); \
    } while(0)

#define PI_FATAL16(msg, value) \
    do { \
        pi__print_sep(); \
        fprintf(stderr, \
            "[PI FATAL] SIMULATION ABORTED\n" \
            "  Message : %s = 0x%04" PRIX16 "\n", \
            (msg), (uint16_t)(value)); \
        pi__location_block(__FILE__, __LINE__, __func__); \
        fprintf(stderr, \
            "  Exit code: 0x%02X\n", \
            (unsigned)(PI_EXIT_CODE_FATAL | (pi__error_count & 0x0Fu))); \
        pi__print_sep(); \
        fflush(stderr); \
        pi__exit_code |= PI_EXIT_CODE_FATAL; \
        pi__sim_end((uint8_t)(pi__exit_code | (pi__error_count & 0x0Fu))); \
    } while(0)

#define PI_FATAL32(msg, value) \
    do { \
        pi__print_sep(); \
        fprintf(stderr, \
            "[PI FATAL] SIMULATION ABORTED\n" \
            "  Message : %s = 0x%08" PRIX32 "\n", \
            (msg), (uint32_t)(value)); \
        pi__location_block(__FILE__, __LINE__, __func__); \
        fprintf(stderr, \
            "  Exit code: 0x%02X\n", \
            (unsigned)(PI_EXIT_CODE_FATAL | (pi__error_count & 0x0Fu))); \
        pi__print_sep(); \
        fflush(stderr); \
        pi__exit_code |= PI_EXIT_CODE_FATAL; \
        pi__sim_end((uint8_t)(pi__exit_code | (pi__error_count & 0x0Fu))); \
    } while(0)

#define PI_FATAL64(msg, value) \
    do { \
        pi__print_sep(); \
        fprintf(stderr, \
            "[PI FATAL] SIMULATION ABORTED\n" \
            "  Message : %s = 0x%016" PRIX64 "\n", \
            (msg), (uint64_t)(value)); \
        pi__location_block(__FILE__, __LINE__, __func__); \
        fprintf(stderr, \
            "  Exit code: 0x%02X\n", \
            (unsigned)(PI_EXIT_CODE_FATAL | (pi__error_count & 0x0Fu))); \
        pi__print_sep(); \
        fflush(stderr); \
        pi__exit_code |= PI_EXIT_CODE_FATAL; \
        pi__sim_end((uint8_t)(pi__exit_code | (pi__error_count & 0x0Fu))); \
    } while(0)

/* =========================================================================
 * ADDRESS-APPENDING MESSAGING — PI_<SEVERITY>ADDR(msg, addr)
 *
 * Append a formatted address value to the message.
 * ========================================================================= */

#define PI_DEBUGADDR(msg, addr) \
    do { \
        fprintf(stderr, "[PI DEBUG] %s @ 0x%0*" PRIX64 "  (%s:%d)\n", \
                (msg), (int)(sizeof(pi_addr_t)*2), \
                (uint64_t)(pi_addr_t)(addr), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_TRACEADDR(msg, addr) \
    do { \
        fprintf(stderr, "[PI TRACE] %s @ 0x%0*" PRIX64 "  (%s:%d)\n", \
                (msg), (int)(sizeof(pi_addr_t)*2), \
                (uint64_t)(pi_addr_t)(addr), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_INFOADDR(msg, addr) \
    do { \
        fprintf(stderr, "[PI INFO ] %s @ 0x%0*" PRIX64 "  (%s:%d)\n", \
                (msg), (int)(sizeof(pi_addr_t)*2), \
                (uint64_t)(pi_addr_t)(addr), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_WARNADDR(msg, addr) \
    do { \
        pi__print_sep(); \
        fprintf(stderr, \
            "[PI WARN ] %s @ 0x%0*" PRIX64 "\n" \
            "  WARNING at %s, line %d, function '%s'\n", \
            (msg), (int)(sizeof(pi_addr_t)*2), (uint64_t)(pi_addr_t)(addr), \
            __FILE__, __LINE__, __func__); \
        pi__print_sep(); \
        fflush(stderr); \
    } while(0)

#define PI_ERRORADDR(msg, addr) \
    do { \
        pi__header_line("PI_ERROR", "STIMULUS", "Explicit error reported by stimulus"); \
        fprintf(stderr, "  Message  : %s @ 0x%0*" PRIX64 "\n", \
                (msg), (int)(sizeof(pi_addr_t)*2), (uint64_t)(pi_addr_t)(addr)); \
        pi__location_block(__FILE__, __LINE__, __func__); \
        pi__footer(); \
        fflush(stderr); \
        pi__increment_error(); \
    } while(0)

#define PI_FATALADDR(msg, addr) \
    do { \
        pi__print_sep(); \
        fprintf(stderr, \
            "[PI FATAL] SIMULATION ABORTED\n" \
            "  Message : %s @ 0x%0*" PRIX64 "\n", \
            (msg), (int)(sizeof(pi_addr_t)*2), (uint64_t)(pi_addr_t)(addr)); \
        pi__location_block(__FILE__, __LINE__, __func__); \
        fprintf(stderr, \
            "  Exit code: 0x%02X\n", \
            (unsigned)(PI_EXIT_CODE_FATAL | (pi__error_count & 0x0Fu))); \
        pi__print_sep(); \
        fflush(stderr); \
        pi__exit_code |= PI_EXIT_CODE_FATAL; \
        pi__sim_end((uint8_t)(pi__exit_code | (pi__error_count & 0x0Fu))); \
    } while(0)

/* =========================================================================
 * STRING-APPENDING MESSAGING — PI_<SEVERITY>STR(msg, comment)
 *
 * Append a supplementary string comment to the message.
 * ========================================================================= */

#define PI_DEBUGSTR(msg, comment) \
    do { \
        fprintf(stderr, "[PI DEBUG] %s : %s  (%s:%d)\n", \
                (msg), (comment), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_TRACESTR(msg, comment) \
    do { \
        fprintf(stderr, "[PI TRACE] %s : %s  (%s:%d)\n", \
                (msg), (comment), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_INFOSTR(msg, comment) \
    do { \
        fprintf(stderr, "[PI INFO ] %s : %s  (%s:%d)\n", \
                (msg), (comment), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_WARNSTR(msg, comment) \
    do { \
        pi__print_sep(); \
        fprintf(stderr, \
            "[PI WARN ] %s : %s\n" \
            "  WARNING at %s, line %d, function '%s'\n", \
            (msg), (comment), __FILE__, __LINE__, __func__); \
        pi__print_sep(); \
        fflush(stderr); \
    } while(0)

#define PI_ERRORSTR(msg, comment) \
    do { \
        pi__header_line("PI_ERROR", "STIMULUS", "Explicit error reported by stimulus"); \
        fprintf(stderr, "  Message  : %s : %s\n", (msg), (comment)); \
        pi__location_block(__FILE__, __LINE__, __func__); \
        pi__footer(); \
        fflush(stderr); \
        pi__increment_error(); \
    } while(0)

#define PI_FATALSTR(msg, comment) \
    do { \
        pi__print_sep(); \
        fprintf(stderr, \
            "[PI FATAL] SIMULATION ABORTED\n" \
            "  Message : %s : %s\n", (msg), (comment)); \
        pi__location_block(__FILE__, __LINE__, __func__); \
        fprintf(stderr, \
            "  Exit code: 0x%02X\n", \
            (unsigned)(PI_EXIT_CODE_FATAL | (pi__error_count & 0x0Fu))); \
        pi__print_sep(); \
        fflush(stderr); \
        pi__exit_code |= PI_EXIT_CODE_FATAL; \
        pi__sim_end((uint8_t)(pi__exit_code | (pi__error_count & 0x0Fu))); \
    } while(0)

/* =========================================================================
 * ID + VALUE COMBINATION — PI_ID_<SEVERITY><N>(id, msg, value)
 *
 * Separate identifier plus formatted value appended to the message.
 * ========================================================================= */

#define PI_ID_DEBUG8(id, msg, value) \
    do { \
        fprintf(stderr, "[PI DEBUG][%s] %s = 0x%02" PRIX8 "  (%s:%d)\n", \
                (id), (msg), (uint8_t)(value), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_ID_DEBUG16(id, msg, value) \
    do { \
        fprintf(stderr, "[PI DEBUG][%s] %s = 0x%04" PRIX16 "  (%s:%d)\n", \
                (id), (msg), (uint16_t)(value), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_ID_DEBUG32(id, msg, value) \
    do { \
        fprintf(stderr, "[PI DEBUG][%s] %s = 0x%08" PRIX32 "  (%s:%d)\n", \
                (id), (msg), (uint32_t)(value), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_ID_DEBUG64(id, msg, value) \
    do { \
        fprintf(stderr, "[PI DEBUG][%s] %s = 0x%016" PRIX64 "  (%s:%d)\n", \
                (id), (msg), (uint64_t)(value), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_ID_TRACE8(id, msg, value) \
    do { \
        fprintf(stderr, "[PI TRACE][%s] %s = 0x%02" PRIX8 "  (%s:%d)\n", \
                (id), (msg), (uint8_t)(value), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_ID_TRACE16(id, msg, value) \
    do { \
        fprintf(stderr, "[PI TRACE][%s] %s = 0x%04" PRIX16 "  (%s:%d)\n", \
                (id), (msg), (uint16_t)(value), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_ID_TRACE32(id, msg, value) \
    do { \
        fprintf(stderr, "[PI TRACE][%s] %s = 0x%08" PRIX32 "  (%s:%d)\n", \
                (id), (msg), (uint32_t)(value), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_ID_TRACE64(id, msg, value) \
    do { \
        fprintf(stderr, "[PI TRACE][%s] %s = 0x%016" PRIX64 "  (%s:%d)\n", \
                (id), (msg), (uint64_t)(value), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_ID_INFO8(id, msg, value) \
    do { \
        fprintf(stderr, "[PI INFO ][%s] %s = 0x%02" PRIX8 "  (%s:%d)\n", \
                (id), (msg), (uint8_t)(value), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_ID_INFO16(id, msg, value) \
    do { \
        fprintf(stderr, "[PI INFO ][%s] %s = 0x%04" PRIX16 "  (%s:%d)\n", \
                (id), (msg), (uint16_t)(value), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_ID_INFO32(id, msg, value) \
    do { \
        fprintf(stderr, "[PI INFO ][%s] %s = 0x%08" PRIX32 "  (%s:%d)\n", \
                (id), (msg), (uint32_t)(value), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_ID_INFO64(id, msg, value) \
    do { \
        fprintf(stderr, "[PI INFO ][%s] %s = 0x%016" PRIX64 "  (%s:%d)\n", \
                (id), (msg), (uint64_t)(value), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_ID_WARN8(id, msg, value) \
    do { \
        pi__print_sep(); \
        fprintf(stderr, \
            "[PI WARN ][%s] %s = 0x%02" PRIX8 "\n" \
            "  WARNING at %s, line %d, function '%s'\n", \
            (id), (msg), (uint8_t)(value), __FILE__, __LINE__, __func__); \
        pi__print_sep(); \
        fflush(stderr); \
    } while(0)

#define PI_ID_WARN16(id, msg, value) \
    do { \
        pi__print_sep(); \
        fprintf(stderr, \
            "[PI WARN ][%s] %s = 0x%04" PRIX16 "\n" \
            "  WARNING at %s, line %d, function '%s'\n", \
            (id), (msg), (uint16_t)(value), __FILE__, __LINE__, __func__); \
        pi__print_sep(); \
        fflush(stderr); \
    } while(0)

#define PI_ID_WARN32(id, msg, value) \
    do { \
        pi__print_sep(); \
        fprintf(stderr, \
            "[PI WARN ][%s] %s = 0x%08" PRIX32 "\n" \
            "  WARNING at %s, line %d, function '%s'\n", \
            (id), (msg), (uint32_t)(value), __FILE__, __LINE__, __func__); \
        pi__print_sep(); \
        fflush(stderr); \
    } while(0)

#define PI_ID_WARN64(id, msg, value) \
    do { \
        pi__print_sep(); \
        fprintf(stderr, \
            "[PI WARN ][%s] %s = 0x%016" PRIX64 "\n" \
            "  WARNING at %s, line %d, function '%s'\n", \
            (id), (msg), (uint64_t)(value), __FILE__, __LINE__, __func__); \
        pi__print_sep(); \
        fflush(stderr); \
    } while(0)

#define PI_ID_ERROR8(id, msg, value) \
    do { \
        pi__header_line("PI_ERROR", "STIMULUS", "Explicit error reported by stimulus"); \
        fprintf(stderr, \
            "  Source   : %s\n" \
            "  Message  : %s = 0x%02" PRIX8 "\n", \
            (id), (msg), (uint8_t)(value)); \
        pi__location_block(__FILE__, __LINE__, __func__); \
        pi__footer(); \
        fflush(stderr); \
        pi__increment_error(); \
    } while(0)

#define PI_ID_ERROR16(id, msg, value) \
    do { \
        pi__header_line("PI_ERROR", "STIMULUS", "Explicit error reported by stimulus"); \
        fprintf(stderr, \
            "  Source   : %s\n" \
            "  Message  : %s = 0x%04" PRIX16 "\n", \
            (id), (msg), (uint16_t)(value)); \
        pi__location_block(__FILE__, __LINE__, __func__); \
        pi__footer(); \
        fflush(stderr); \
        pi__increment_error(); \
    } while(0)

#define PI_ID_ERROR32(id, msg, value) \
    do { \
        pi__header_line("PI_ERROR", "STIMULUS", "Explicit error reported by stimulus"); \
        fprintf(stderr, \
            "  Source   : %s\n" \
            "  Message  : %s = 0x%08" PRIX32 "\n", \
            (id), (msg), (uint32_t)(value)); \
        pi__location_block(__FILE__, __LINE__, __func__); \
        pi__footer(); \
        fflush(stderr); \
        pi__increment_error(); \
    } while(0)

#define PI_ID_ERROR64(id, msg, value) \
    do { \
        pi__header_line("PI_ERROR", "STIMULUS", "Explicit error reported by stimulus"); \
        fprintf(stderr, \
            "  Source   : %s\n" \
            "  Message  : %s = 0x%016" PRIX64 "\n", \
            (id), (msg), (uint64_t)(value)); \
        pi__location_block(__FILE__, __LINE__, __func__); \
        pi__footer(); \
        fflush(stderr); \
        pi__increment_error(); \
    } while(0)

#define PI_ID_FATAL8(id, msg, value) \
    do { \
        pi__print_sep(); \
        fprintf(stderr, \
            "[PI FATAL][%s] SIMULATION ABORTED\n" \
            "  Message : %s = 0x%02" PRIX8 "\n", \
            (id), (msg), (uint8_t)(value)); \
        pi__location_block(__FILE__, __LINE__, __func__); \
        fprintf(stderr, \
            "  Exit code: 0x%02X\n", \
            (unsigned)(PI_EXIT_CODE_FATAL | (pi__error_count & 0x0Fu))); \
        pi__print_sep(); \
        fflush(stderr); \
        pi__exit_code |= PI_EXIT_CODE_FATAL; \
        pi__sim_end((uint8_t)(pi__exit_code | (pi__error_count & 0x0Fu))); \
    } while(0)

#define PI_ID_FATAL16(id, msg, value) \
    do { \
        pi__print_sep(); \
        fprintf(stderr, \
            "[PI FATAL][%s] SIMULATION ABORTED\n" \
            "  Message : %s = 0x%04" PRIX16 "\n", \
            (id), (msg), (uint16_t)(value)); \
        pi__location_block(__FILE__, __LINE__, __func__); \
        fprintf(stderr, \
            "  Exit code: 0x%02X\n", \
            (unsigned)(PI_EXIT_CODE_FATAL | (pi__error_count & 0x0Fu))); \
        pi__print_sep(); \
        fflush(stderr); \
        pi__exit_code |= PI_EXIT_CODE_FATAL; \
        pi__sim_end((uint8_t)(pi__exit_code | (pi__error_count & 0x0Fu))); \
    } while(0)

#define PI_ID_FATAL32(id, msg, value) \
    do { \
        pi__print_sep(); \
        fprintf(stderr, \
            "[PI FATAL][%s] SIMULATION ABORTED\n" \
            "  Message : %s = 0x%08" PRIX32 "\n", \
            (id), (msg), (uint32_t)(value)); \
        pi__location_block(__FILE__, __LINE__, __func__); \
        fprintf(stderr, \
            "  Exit code: 0x%02X\n", \
            (unsigned)(PI_EXIT_CODE_FATAL | (pi__error_count & 0x0Fu))); \
        pi__print_sep(); \
        fflush(stderr); \
        pi__exit_code |= PI_EXIT_CODE_FATAL; \
        pi__sim_end((uint8_t)(pi__exit_code | (pi__error_count & 0x0Fu))); \
    } while(0)

#define PI_ID_FATAL64(id, msg, value) \
    do { \
        pi__print_sep(); \
        fprintf(stderr, \
            "[PI FATAL][%s] SIMULATION ABORTED\n" \
            "  Message : %s = 0x%016" PRIX64 "\n", \
            (id), (msg), (uint64_t)(value)); \
        pi__location_block(__FILE__, __LINE__, __func__); \
        fprintf(stderr, \
            "  Exit code: 0x%02X\n", \
            (unsigned)(PI_EXIT_CODE_FATAL | (pi__error_count & 0x0Fu))); \
        pi__print_sep(); \
        fflush(stderr); \
        pi__exit_code |= PI_EXIT_CODE_FATAL; \
        pi__sim_end((uint8_t)(pi__exit_code | (pi__error_count & 0x0Fu))); \
    } while(0)

/* =========================================================================
 * ID + ADDRESS COMBINATION — PI_ID_<SEVERITY>ADDR(id, msg, addr)
 * ========================================================================= */

#define PI_ID_DEBUGADDR(id, msg, addr) \
    do { \
        fprintf(stderr, "[PI DEBUG][%s] %s @ 0x%0*" PRIX64 "  (%s:%d)\n", \
                (id), (msg), (int)(sizeof(pi_addr_t)*2), \
                (uint64_t)(pi_addr_t)(addr), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_ID_TRACEADDR(id, msg, addr) \
    do { \
        fprintf(stderr, "[PI TRACE][%s] %s @ 0x%0*" PRIX64 "  (%s:%d)\n", \
                (id), (msg), (int)(sizeof(pi_addr_t)*2), \
                (uint64_t)(pi_addr_t)(addr), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_ID_INFOADDR(id, msg, addr) \
    do { \
        fprintf(stderr, "[PI INFO ][%s] %s @ 0x%0*" PRIX64 "  (%s:%d)\n", \
                (id), (msg), (int)(sizeof(pi_addr_t)*2), \
                (uint64_t)(pi_addr_t)(addr), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_ID_WARNADDR(id, msg, addr) \
    do { \
        pi__print_sep(); \
        fprintf(stderr, \
            "[PI WARN ][%s] %s @ 0x%0*" PRIX64 "\n" \
            "  WARNING at %s, line %d, function '%s'\n", \
            (id), (msg), (int)(sizeof(pi_addr_t)*2), \
            (uint64_t)(pi_addr_t)(addr), __FILE__, __LINE__, __func__); \
        pi__print_sep(); \
        fflush(stderr); \
    } while(0)

#define PI_ID_ERRORADDR(id, msg, addr) \
    do { \
        pi__header_line("PI_ERROR", "STIMULUS", "Explicit error reported by stimulus"); \
        fprintf(stderr, \
            "  Source   : %s\n" \
            "  Message  : %s @ 0x%0*" PRIX64 "\n", \
            (id), (msg), (int)(sizeof(pi_addr_t)*2), \
            (uint64_t)(pi_addr_t)(addr)); \
        pi__location_block(__FILE__, __LINE__, __func__); \
        pi__footer(); \
        fflush(stderr); \
        pi__increment_error(); \
    } while(0)

#define PI_ID_FATALADDR(id, msg, addr) \
    do { \
        pi__print_sep(); \
        fprintf(stderr, \
            "[PI FATAL][%s] SIMULATION ABORTED\n" \
            "  Message : %s @ 0x%0*" PRIX64 "\n", \
            (id), (msg), (int)(sizeof(pi_addr_t)*2), \
            (uint64_t)(pi_addr_t)(addr)); \
        pi__location_block(__FILE__, __LINE__, __func__); \
        fprintf(stderr, \
            "  Exit code: 0x%02X\n", \
            (unsigned)(PI_EXIT_CODE_FATAL | (pi__error_count & 0x0Fu))); \
        pi__print_sep(); \
        fflush(stderr); \
        pi__exit_code |= PI_EXIT_CODE_FATAL; \
        pi__sim_end((uint8_t)(pi__exit_code | (pi__error_count & 0x0Fu))); \
    } while(0)

/* =========================================================================
 * ID + STRING COMBINATION — PI_ID_<SEVERITY>STR(id, msg, comment)
 * ========================================================================= */

#define PI_ID_DEBUGSTR(id, msg, comment) \
    do { \
        fprintf(stderr, "[PI DEBUG][%s] %s : %s  (%s:%d)\n", \
                (id), (msg), (comment), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_ID_TRACESTR(id, msg, comment) \
    do { \
        fprintf(stderr, "[PI TRACE][%s] %s : %s  (%s:%d)\n", \
                (id), (msg), (comment), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_ID_INFOSTR(id, msg, comment) \
    do { \
        fprintf(stderr, "[PI INFO ][%s] %s : %s  (%s:%d)\n", \
                (id), (msg), (comment), __FILE__, __LINE__); \
        fflush(stderr); \
    } while(0)

#define PI_ID_WARNSTR(id, msg, comment) \
    do { \
        pi__print_sep(); \
        fprintf(stderr, \
            "[PI WARN ][%s] %s : %s\n" \
            "  WARNING at %s, line %d, function '%s'\n", \
            (id), (msg), (comment), __FILE__, __LINE__, __func__); \
        pi__print_sep(); \
        fflush(stderr); \
    } while(0)

#define PI_ID_ERRORSTR(id, msg, comment) \
    do { \
        pi__header_line("PI_ERROR", "STIMULUS", "Explicit error reported by stimulus"); \
        fprintf(stderr, \
            "  Source   : %s\n" \
            "  Message  : %s : %s\n", (id), (msg), (comment)); \
        pi__location_block(__FILE__, __LINE__, __func__); \
        pi__footer(); \
        fflush(stderr); \
        pi__increment_error(); \
    } while(0)

#define PI_ID_FATALSTR(id, msg, comment) \
    do { \
        pi__print_sep(); \
        fprintf(stderr, \
            "[PI FATAL][%s] SIMULATION ABORTED\n" \
            "  Message : %s : %s\n", (id), (msg), (comment)); \
        pi__location_block(__FILE__, __LINE__, __func__); \
        fprintf(stderr, \
            "  Exit code: 0x%02X\n", \
            (unsigned)(PI_EXIT_CODE_FATAL | (pi__error_count & 0x0Fu))); \
        pi__print_sep(); \
        fflush(stderr); \
        pi__exit_code |= PI_EXIT_CODE_FATAL; \
        pi__sim_end((uint8_t)(pi__exit_code | (pi__error_count & 0x0Fu))); \
    } while(0)

#endif /* PI_MSG_H */
