/* SPDX-License-Identifier: Apache-2.0 */
/* Copyright 2026 thcoura */
/*
 * pi_util_internal.h — Internal helpers: error formatting, bit analysis,
 *                       simulation-end signalling via EXIT register.
 *
 * NOT part of the public API.  Include only from pi_reg_core.h and
 * pi_msg.h.  User code must never include this file directly.
 *
 * Simulation end:
 *   pi__sim_end() writes the exit code to PI_COMM_EXIT.  The SV module
 *   pi_tb_top monitors this register and calls $finish.  After writing, C
 *   also calls exit() as a fallback for environments where the SV monitor
 *   does not respond (e.g., standalone bare-metal runs).
 */

#ifndef PI_UTIL_INTERNAL_H
#define PI_UTIL_INTERNAL_H

#include "pi_types.h"
#include "pi_comm_map.h"
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <inttypes.h>

/* =========================================================================
 * Column widths for separator lines
 * ========================================================================= */
#define PI__SEP_WIDTH  80

static inline void pi__print_sep(void) {
    int i;
    for (i = 0; i < PI__SEP_WIDTH; i++) fputc('=', stderr);
    fputc('\n', stderr);
}
static inline void pi__print_sub(void) {
    int i;
    for (i = 0; i < PI__SEP_WIDTH; i++) fputc('-', stderr);
    fputc('\n', stderr);
}

/* =========================================================================
 * pi__bin_str64
 * Convert a value into a binary string with underscore grouping every 4
 * bits.  buf must be at least 80 bytes.
 * ========================================================================= */
static inline void pi__bin_str64(uint64_t v, int width_bits, char* buf) {
    int i, bit_idx = 0, pos = 0;
    char raw[65];
    raw[64] = '\0';
    for (i = 63; i >= 0; i--)
        raw[63 - i] = (char)('0' + ((v >> i) & 1u));
    for (i = 64 - width_bits; i < 64; i++) {
        if (bit_idx > 0 && (bit_idx % 4) == 0) buf[pos++] = '_';
        buf[pos++] = raw[i];
        bit_idx++;
    }
    buf[pos] = '\0';
}

/* =========================================================================
 * pi__list_differing_bits
 * ========================================================================= */
static inline void pi__list_differing_bits(uint64_t a, uint64_t b,
                                            uint64_t mask, int width_bits,
                                            char* buf) {
    int i, first = 1, cnt = 0, pos = 0;
    uint64_t diff = (a ^ b) & mask;
    if (diff == 0) { strcpy(buf, "(none)"); return; }
    for (i = 0; i < width_bits; i++) {
        if ((diff >> i) & 1u) {
            if (!first) { buf[pos++] = ','; buf[pos++] = ' '; }
            pos += sprintf(buf + pos, "[%d]", i);
            first = 0;
            cnt++;
            if (cnt >= 32) { strcpy(buf + pos, ", ..."); return; }
        }
    }
    buf[pos] = '\0';
}

/* =========================================================================
 * pi__bus_full_name
 * ========================================================================= */
static inline const char* pi__bus_full_name(const char* tag) {
    if (strcmp(tag, "AHB")   == 0) return "AHB";
    if (strcmp(tag, "APB")   == 0) return "APB";
    if (strcmp(tag, "AXI")   == 0) return "AXI3";
    if (strcmp(tag, "AXI4")  == 0) return "AXI4";
    if (strcmp(tag, "AXI4S") == 0) return "AXI4-Stream";
    if (strcmp(tag, "ACE")   == 0) return "ACE";
    return tag;
}

/* =========================================================================
 * pi__sim_end  — signal end of simulation
 *
 * Writes the exit code to the PI_COMM_EXIT register so the SV pi_tb_top
 * module can observe it and call $finish for an orderly simulation shutdown.
 * After writing, calls exit() as a fallback for bare-metal environments.
 * ========================================================================= */
static inline void pi__sim_end(uint8_t exit_code) {
    PI_COMM_EXIT = (uint32_t)exit_code;
    /* In simulation: the SV pi_tb_top monitor sees PI_COMM_EXIT written and
       calls $finish, ending the simulation before exit() takes effect.
       In bare-metal / emulation: exit() terminates the process. */
    exit((int)exit_code);
}

/* =========================================================================
 * pi__increment_error
 * ========================================================================= */
static inline void pi__increment_error(void) {
    pi__fail_status = 1;
    if (pi__error_count < 0xFFFFu) pi__error_count++;
    if (pi__error_count >= (uint16_t)PI_MAX_ERRORS) {
        fprintf(stderr,
            "\n[PI API FATAL] Maximum error count (%u) reached.  "
            "Aborting test.\n"
            "  Exit code: 0x%02X\n\n",
            (unsigned)PI_MAX_ERRORS,
            (unsigned)(PI_EXIT_CODE_MAX_ERROR | (pi__error_count & 0x0Fu)));
        pi__exit_code |= PI_EXIT_CODE_MAX_ERROR;
        fflush(stderr);
        pi__sim_end((uint8_t)(pi__exit_code | (pi__error_count & 0x0Fu)));
    }
}

/* =========================================================================
 * pi__header_line / pi__location_block / pi__data_block / pi__footer
 * ========================================================================= */
static inline void pi__header_line(const char* macro_name,
                                    const char* bus_tag,
                                    const char* description) {
    pi__print_sep();
    fprintf(stderr, "[PI API ERROR]  %s  —  %s bus  —  %s\n",
            macro_name, bus_tag, description);
    pi__print_sep();
}

static inline void pi__location_block(const char* file, int line,
                                       const char* func) {
    fprintf(stderr,
        "  Source File  : %s\n"
        "  Source Line  : %d\n"
        "  Function     : %s\n",
        file, line, func);
}

static inline void pi__data_block(const char* bus_tag,
                                   uint64_t    address,
                                   int         has_write,
                                   uint64_t    write_data,
                                   int         has_expect,
                                   uint64_t    expect_data,
                                   uint64_t    actual_data,
                                   uint64_t    mask,
                                   int         width_bits) {
    char bin_act[80], bin_exp[80], bin_wrt[80], bin_msk[80], bin_dif[80];
    char bits_list[256];
    uint64_t diff = (actual_data ^ expect_data) & mask;
    const char* full_name = pi__bus_full_name(bus_tag);
    int hw = width_bits / 4;

    pi__bin_str64(actual_data,  width_bits, bin_act);
    pi__bin_str64(expect_data,  width_bits, bin_exp);
    pi__bin_str64(mask,         width_bits, bin_msk);
    pi__bin_str64(diff,         width_bits, bin_dif);
    pi__list_differing_bits(actual_data, expect_data, mask, width_bits, bits_list);

    fprintf(stderr, "  Bus Protocol : %s\n", full_name);
    fprintf(stderr, "  Bus Address  : 0x%0*" PRIX64 "\n", hw, address);
    if (has_write) {
        pi__bin_str64(write_data, width_bits, bin_wrt);
        fprintf(stderr, "  Write Data   : 0x%0*" PRIX64 "  (binary: %s)\n",
                hw, write_data, bin_wrt);
    }
    if (has_expect) {
        fprintf(stderr, "  Expected     : 0x%0*" PRIX64 "  (binary: %s)\n",
                hw, expect_data, bin_exp);
    }
    fprintf(stderr, "  Actual Read  : 0x%0*" PRIX64 "  (binary: %s)\n",
            hw, actual_data, bin_act);
    if (has_expect) {
        fprintf(stderr, "  Diff (XOR)   : 0x%0*" PRIX64 "  (binary: %s)\n",
                hw, diff, bin_dif);
        fprintf(stderr, "  Failing Bits : %s\n", bits_list);
        fprintf(stderr, "  Compare Mask : 0x%0*" PRIX64 "  (binary: %s)\n",
                hw, mask, bin_msk);
    }
}

static inline void pi__footer(void) {
    pi__print_sep();
    fprintf(stderr, "\n");
    fflush(stderr);
}

#endif /* PI_UTIL_INTERNAL_H */
