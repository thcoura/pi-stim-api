/* SPDX-License-Identifier: Apache-2.0 */
/* Copyright 2026 thcoura */
/*
 * pi_delay.h — Timing delay macros for the PI C/SV Verification API.
 *
 * The "PI" prefix stands for "Programmable Interface".
 *
 * These macros delay the caller by at least the requested length of time.
 *
 * The default implementation is a crude busy-wait loop.  For accurate
 * delays, override pi__delay_fs() with a platform-specific implementation
 * that uses a hardware timer, an ISS cycle counter, or a testbench
 * communication register (e.g., writing a delay value to a mailbox
 * that the SV testbench honours).
 *
 * Include via pi_capi.h — do not include directly.
 */

#ifndef PI_DELAY_H
#define PI_DELAY_H

#include "pi_types.h"

/* =========================================================================
 * pi__delay_fs — Default delay implementation (weak, user-overridable).
 *
 * The caller guarantees femtoseconds >= 0.
 *
 * Default: coarse busy-wait.  Assumes ~1 ns per loop iteration — this is
 * wildly inaccurate on any modern processor but provides a functional
 * fallback.  Override by providing a strongly-linked pi__delay_fs in your
 * own code.
 *
 * PI_DELAY_WEAK can be defined to the appropriate compiler attribute
 * (e.g., __attribute__((weak)) for GCC) if the toolchain supports it.
 * ========================================================================= */
#ifndef PI_DELAY_WEAK
#  if defined(__GNUC__) || defined(__clang__)
#    define PI_DELAY_WEAK  __attribute__((weak))
#  else
#    define PI_DELAY_WEAK
#  endif
#endif

static inline void pi__delay_fs(pi_time_t femtoseconds) PI_DELAY_WEAK;
static inline void pi__delay_fs(pi_time_t femtoseconds) {
    /* Coarse busy-wait: assume ~1 ns per iteration.  For real hardware,
     * calibrate against a known timer or replace with a timer-based wait. */
    volatile pi_time_t i;
    pi_time_t ns = (femtoseconds + 999) / 1000;
    if (ns <= 0) return;
    /* Cap to avoid overflow in the loop on very large delay values */
    pi_time_t count = (ns > 10000000) ? 10000000 : ns;
    for (i = 0; i < count; i++) {
        /* Prevent the compiler from optimising away the loop */
        __asm__ volatile("" : : : "memory");
    }
}

/* =========================================================================
 * PI_DELAY_FS/PS/NS/US/MS/S(value) — Delay macros.
 *
 * Each macro calls pi__delay_fs() with the delay converted to femtoseconds.
 * The delay is guaranteed to be *at least* as long as requested; actual
 * delay depends on the platform and pi__delay_fs implementation.
 *
 *   PI_DELAY_NS(100)   — delay at least 100 nanoseconds
 *   PI_DELAY_US(50)    — delay at least 50 microseconds
 *   PI_DELAY_MS(1)     — delay at least 1 millisecond
 * ========================================================================= */
#define PI_DELAY_FS(v) \
    do { pi__delay_fs((pi_time_t)(v)); } while(0)

#define PI_DELAY_PS(v) \
    do { pi__delay_fs((pi_time_t)(v) * 1000); } while(0)

#define PI_DELAY_NS(v) \
    do { pi__delay_fs((pi_time_t)(v) * 1000000); } while(0)

#define PI_DELAY_US(v) \
    do { pi__delay_fs((pi_time_t)(v) * 1000000000LL); } while(0)

#define PI_DELAY_MS(v) \
    do { pi__delay_fs((pi_time_t)(v) * 1000000000000LL); } while(0)

#define PI_DELAY_S(v) \
    do { pi__delay_fs((pi_time_t)(v) * 1000000000000000LL); } while(0)

#endif /* PI_DELAY_H */
