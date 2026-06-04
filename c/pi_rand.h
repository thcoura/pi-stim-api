/* SPDX-License-Identifier: Apache-2.0 */
/* Copyright 2026 thcoura */
/*
 * pi_rand.h — Random-number macros for the PI C/SV Verification API.
 *
 * The "PI" prefix stands for "Programmable Interface".
 *
 * These macros generate uniform random values.
 *
 * The default implementation uses the standard C library rand() function.
 * For better quality or reproducibility, override pi__rand_seed() and/or
 * pi__rand_impl() with a platform-specific generator (e.g., a hardware
 * RNG, a LFSR, or a testbench-provided random value via mailbox).
 *
 * Include via pi_capi.h — do not include directly.
 */

#ifndef PI_RAND_H
#define PI_RAND_H

#include "pi_types.h"
#include <stdlib.h>

/* =========================================================================
 * pi__rand_impl — Internal random generator (weak, user-overridable).
 *
 * Returns a pseudo-random uint32_t.  The default uses C library rand().
 * Override by providing a strongly-linked pi__rand_impl in your own code
 * (e.g., to use a hardware TRNG or a deterministic LFSR for reproducibility).
 * ========================================================================= */
#ifndef PI_RAND_WEAK
#  if defined(__GNUC__) || defined(__clang__)
#    define PI_RAND_WEAK  __attribute__((weak))
#  else
#    define PI_RAND_WEAK
#  endif
#endif

static inline uint32_t pi__rand_impl(void) PI_RAND_WEAK;
static inline uint32_t pi__rand_impl(void) {
    int r1 = rand();
    int r2 = rand();
    /* Combine two 15-bit rand() calls (RAND_MAX ≥ 32767 per ISO C) into
     * a 30-bit value with better distribution than a single call. */
    return (uint32_t)((unsigned)r1 & 0x7FFFu)
         | (uint32_t)(((unsigned)r2 & 0x7FFFu) << 15);
}

/* =========================================================================
 * Internal range helper — used by PI_RAND_RANGE<N> macros.
 *
 * Returns a uniformly distributed value in [low, high].  If low > high the
 * bounds are silently swapped.
 * Uses rejection sampling to avoid modulo bias.
 * ========================================================================= */
static inline uint64_t pi__rand_range64(uint64_t low, uint64_t high) {
    if (low > high) { uint64_t t = low; low = high; high = t; }
    uint64_t range = high - low;
    /* Build a 64-bit random value from two 32-bit halves */
    uint64_t r = ((uint64_t)pi__rand_impl() << 32) | (uint64_t)pi__rand_impl();
    if (range == UINT64_MAX) return r;
    uint64_t limit = UINT64_MAX - (UINT64_MAX % (range + 1));
    while (r >= limit) {
        r = ((uint64_t)pi__rand_impl() << 32) | (uint64_t)pi__rand_impl();
    }
    return low + (r % (range + 1));
}

/* =========================================================================
 * PI_RAND_GET<N>(&value) — Get <N> bits of uniform random data.
 *
 *   PI_RAND_GET8 (my_byte);   // my_byte  ← random [0..255]
 *   PI_RAND_GET32(my_word);   // my_word  ← random [0..2³²−1]
 * ========================================================================= */
#define PI_RAND_GET8(var) \
    do { (var) = (uint8_t)(pi__rand_impl() & 0xFFu); } while(0)

#define PI_RAND_GET16(var) \
    do { (var) = (uint16_t)(pi__rand_impl() & 0xFFFFu); } while(0)

#define PI_RAND_GET32(var) \
    do { (var) = pi__rand_impl(); } while(0)

#define PI_RAND_GET64(var) \
    do { \
        (var) = ((uint64_t)pi__rand_impl() << 32) \
              |  (uint64_t)pi__rand_impl(); \
    } while(0)

/* =========================================================================
 * PI_RAND_RANGE<N>(&value, low, high) — Random value in [low, high].
 *
 * Places a uniformly-distributed random value into 'value' such that
 * low ≤ value ≤ high.  If low > high the bounds are swapped.
 *
 *   PI_RAND_RANGE32(delay, 10u, 100u);   // delay ∈ [10, 100]
 * ========================================================================= */
#define PI_RAND_RANGE8(var, lo, hi) \
    do { \
        uint8_t pi__l = (uint8_t)(lo); \
        uint8_t pi__h = (uint8_t)(hi); \
        (var) = (uint8_t)pi__rand_range64((uint64_t)pi__l, (uint64_t)pi__h); \
    } while(0)

#define PI_RAND_RANGE16(var, lo, hi) \
    do { \
        uint16_t pi__l = (uint16_t)(lo); \
        uint16_t pi__h = (uint16_t)(hi); \
        (var) = (uint16_t)pi__rand_range64((uint64_t)pi__l, (uint64_t)pi__h); \
    } while(0)

#define PI_RAND_RANGE32(var, lo, hi) \
    do { \
        uint32_t pi__l = (uint32_t)(lo); \
        uint32_t pi__h = (uint32_t)(hi); \
        (var) = (uint32_t)pi__rand_range64((uint64_t)pi__l, (uint64_t)pi__h); \
    } while(0)

#define PI_RAND_RANGE64(var, lo, hi) \
    do { \
        uint64_t pi__l = (uint64_t)(lo); \
        uint64_t pi__h = (uint64_t)(hi); \
        (var) = pi__rand_range64(pi__l, pi__h); \
    } while(0)

#endif /* PI_RAND_H */
