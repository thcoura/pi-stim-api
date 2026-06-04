/* SPDX-License-Identifier: Apache-2.0 */
/* Copyright 2026 thcoura */
/*
 * pi_ahb.h — AHB register-access macros
 *
 * Wraps every core operation with the "AHB" bus tag so that all error
 * messages, log entries, and SV-side protocol checks are AHB-specific.
 *
 * The "PI" prefix stands for "Programmable Interface".
 *
 * Naming convention:  PI_AHB_<OPERATION><WIDTH>
 *   Width suffixes: 8, 16, 32, 64 (data bus width in bits)
 *   The macro type-letter coding scheme:
 *     R  = Read        W  = Write      E  = Expect
 *     M  = Mask        B  = Bit-op     WAIT = poll
 *     RMW = read-modify-write          ERR = expect error response
 */

#ifndef PI_AHB_H
#define PI_AHB_H

#include "pi_reg_core.h"

/* =========================================================================
 * READ
 * ========================================================================= */
#define PI_AHB_R8(addr, destvar)   PI__R8("AHB",  addr, destvar)
#define PI_AHB_R16(addr, destvar)  PI__R16("AHB", addr, destvar)
#define PI_AHB_R32(addr, destvar)  PI__R32("AHB", addr, destvar)
#define PI_AHB_R64(addr, destvar)  PI__R64("AHB", addr, destvar)

/* =========================================================================
 * READ + EXPECT
 * ========================================================================= */
#define PI_AHB_RE8(addr, exp)   PI__RE8("AHB",  addr, exp)
#define PI_AHB_RE16(addr, exp)  PI__RE16("AHB", addr, exp)
#define PI_AHB_RE32(addr, exp)  PI__RE32("AHB", addr, exp)
#define PI_AHB_RE64(addr, exp)  PI__RE64("AHB", addr, exp)

/* =========================================================================
 * READ + EXPECT + MASK
 * ========================================================================= */
#define PI_AHB_REM8(addr, exp, mask)   PI__REM8("AHB",  addr, exp, mask)
#define PI_AHB_REM16(addr, exp, mask)  PI__REM16("AHB", addr, exp, mask)
#define PI_AHB_REM32(addr, exp, mask)  PI__REM32("AHB", addr, exp, mask)
#define PI_AHB_REM64(addr, exp, mask)  PI__REM64("AHB", addr, exp, mask)

/* =========================================================================
 * READ INTO VAR + EXPECT
 * ========================================================================= */
#define PI_AHB_RRE8(addr, dv, exp)   PI__RRE8("AHB",  addr, dv, exp)
#define PI_AHB_RRE16(addr, dv, exp)  PI__RRE16("AHB", addr, dv, exp)
#define PI_AHB_RRE32(addr, dv, exp)  PI__RRE32("AHB", addr, dv, exp)
#define PI_AHB_RRE64(addr, dv, exp)  PI__RRE64("AHB", addr, dv, exp)

/* =========================================================================
 * READ INTO VAR + EXPECT + MASK
 * ========================================================================= */
#define PI_AHB_RREM8(addr, dv, exp, mask)   PI__RREM8("AHB",  addr, dv, exp, mask)
#define PI_AHB_RREM16(addr, dv, exp, mask)  PI__RREM16("AHB", addr, dv, exp, mask)
#define PI_AHB_RREM32(addr, dv, exp, mask)  PI__RREM32("AHB", addr, dv, exp, mask)
#define PI_AHB_RREM64(addr, dv, exp, mask)  PI__RREM64("AHB", addr, dv, exp, mask)

/* =========================================================================
 * RANGE CHECK — UNSIGNED
 * ========================================================================= */
#define PI_AHB_RELU8(addr, lo, hi)   PI__RELU8("AHB",  addr, lo, hi)
#define PI_AHB_RELU16(addr, lo, hi)  PI__RELU16("AHB", addr, lo, hi)
#define PI_AHB_RELU32(addr, lo, hi)  PI__RELU32("AHB", addr, lo, hi)
#define PI_AHB_RELU64(addr, lo, hi)  PI__RELU64("AHB", addr, lo, hi)

/* =========================================================================
 * RANGE CHECK — SIGNED
 * ========================================================================= */
#define PI_AHB_RELS8(addr, lo, hi)   PI__RELS8("AHB",  addr, lo, hi)
#define PI_AHB_RELS16(addr, lo, hi)  PI__RELS16("AHB", addr, lo, hi)
#define PI_AHB_RELS32(addr, lo, hi)  PI__RELS32("AHB", addr, lo, hi)
#define PI_AHB_RELS64(addr, lo, hi)  PI__RELS64("AHB", addr, lo, hi)

/* =========================================================================
 * WRITE
 * ========================================================================= */
#define PI_AHB_W8(addr, wdata)   PI__W8("AHB",  addr, wdata)
#define PI_AHB_W16(addr, wdata)  PI__W16("AHB", addr, wdata)
#define PI_AHB_W32(addr, wdata)  PI__W32("AHB", addr, wdata)
#define PI_AHB_W64(addr, wdata)  PI__W64("AHB", addr, wdata)

/* =========================================================================
 * WRITE + READBACK (compare with write_data)
 * ========================================================================= */
#define PI_AHB_WR8(addr, wdata)   PI__WR8("AHB",  addr, wdata)
#define PI_AHB_WR16(addr, wdata)  PI__WR16("AHB", addr, wdata)
#define PI_AHB_WR32(addr, wdata)  PI__WR32("AHB", addr, wdata)
#define PI_AHB_WR64(addr, wdata)  PI__WR64("AHB", addr, wdata)

/* =========================================================================
 * WRITE + READBACK + MASK
 * ========================================================================= */
#define PI_AHB_WRM8(addr, wdata, mask)   PI__WRM8("AHB",  addr, wdata, mask)
#define PI_AHB_WRM16(addr, wdata, mask)  PI__WRM16("AHB", addr, wdata, mask)
#define PI_AHB_WRM32(addr, wdata, mask)  PI__WRM32("AHB", addr, wdata, mask)
#define PI_AHB_WRM64(addr, wdata, mask)  PI__WRM64("AHB", addr, wdata, mask)

/* =========================================================================
 * WRITE + READBACK + EXPECT
 * ========================================================================= */
#define PI_AHB_WRE8(addr, wdata, exp)   PI__WRE8("AHB",  addr, wdata, exp)
#define PI_AHB_WRE16(addr, wdata, exp)  PI__WRE16("AHB", addr, wdata, exp)
#define PI_AHB_WRE32(addr, wdata, exp)  PI__WRE32("AHB", addr, wdata, exp)
#define PI_AHB_WRE64(addr, wdata, exp)  PI__WRE64("AHB", addr, wdata, exp)

/* =========================================================================
 * WRITE + READBACK + EXPECT + MASK
 * ========================================================================= */
#define PI_AHB_WREM8(addr, wdata, exp, mask)   PI__WREM8("AHB",  addr, wdata, exp, mask)
#define PI_AHB_WREM16(addr, wdata, exp, mask)  PI__WREM16("AHB", addr, wdata, exp, mask)
#define PI_AHB_WREM32(addr, wdata, exp, mask)  PI__WREM32("AHB", addr, wdata, exp, mask)
#define PI_AHB_WREM64(addr, wdata, exp, mask)  PI__WREM64("AHB", addr, wdata, exp, mask)

/* =========================================================================
 * READ-MODIFY-WRITE
 * ========================================================================= */
#define PI_AHB_RMW8(addr, wdata, mask)   PI__RMW8("AHB",  addr, wdata, mask)
#define PI_AHB_RMW16(addr, wdata, mask)  PI__RMW16("AHB", addr, wdata, mask)
#define PI_AHB_RMW32(addr, wdata, mask)  PI__RMW32("AHB", addr, wdata, mask)
#define PI_AHB_RMW64(addr, wdata, mask)  PI__RMW64("AHB", addr, wdata, mask)

/* =========================================================================
 * READ-MODIFY-WRITE + READBACK
 * ========================================================================= */
#define PI_AHB_RMWR8(addr, wdata, mask)   PI__RMWR8("AHB",  addr, wdata, mask)
#define PI_AHB_RMWR16(addr, wdata, mask)  PI__RMWR16("AHB", addr, wdata, mask)
#define PI_AHB_RMWR32(addr, wdata, mask)  PI__RMWR32("AHB", addr, wdata, mask)
#define PI_AHB_RMWR64(addr, wdata, mask)  PI__RMWR64("AHB", addr, wdata, mask)

/* =========================================================================
 * POLL UNTIL MATCH
 * ========================================================================= */
#define PI_AHB_WAIT_RE8(addr, exp, natt)   PI__WAIT_RE8("AHB",  addr, exp, natt)
#define PI_AHB_WAIT_RE16(addr, exp, natt)  PI__WAIT_RE16("AHB", addr, exp, natt)
#define PI_AHB_WAIT_RE32(addr, exp, natt)  PI__WAIT_RE32("AHB", addr, exp, natt)
#define PI_AHB_WAIT_RE64(addr, exp, natt)  PI__WAIT_RE64("AHB", addr, exp, natt)

#define PI_AHB_WAIT_REM8(addr, exp, mask, natt)   PI__WAIT_REM8("AHB",  addr, exp, mask, natt)
#define PI_AHB_WAIT_REM16(addr, exp, mask, natt)  PI__WAIT_REM16("AHB", addr, exp, mask, natt)
#define PI_AHB_WAIT_REM32(addr, exp, mask, natt)  PI__WAIT_REM32("AHB", addr, exp, mask, natt)
#define PI_AHB_WAIT_REM64(addr, exp, mask, natt)  PI__WAIT_REM64("AHB", addr, exp, mask, natt)

/* =========================================================================
 * BIT OPERATIONS
 * ========================================================================= */
#define PI_AHB_BSET8(addr, mask)   PI__BSET8("AHB",  addr, mask)
#define PI_AHB_BSET16(addr, mask)  PI__BSET16("AHB", addr, mask)
#define PI_AHB_BSET32(addr, mask)  PI__BSET32("AHB", addr, mask)
#define PI_AHB_BSET64(addr, mask)  PI__BSET64("AHB", addr, mask)

#define PI_AHB_BCLR8(addr, mask)   PI__BCLR8("AHB",  addr, mask)
#define PI_AHB_BCLR16(addr, mask)  PI__BCLR16("AHB", addr, mask)
#define PI_AHB_BCLR32(addr, mask)  PI__BCLR32("AHB", addr, mask)
#define PI_AHB_BCLR64(addr, mask)  PI__BCLR64("AHB", addr, mask)

#define PI_AHB_BINV8(addr, mask)   PI__BINV8("AHB",  addr, mask)
#define PI_AHB_BINV16(addr, mask)  PI__BINV16("AHB", addr, mask)
#define PI_AHB_BINV32(addr, mask)  PI__BINV32("AHB", addr, mask)
#define PI_AHB_BINV64(addr, mask)  PI__BINV64("AHB", addr, mask)

/* =========================================================================
 * ERROR-RESPONSE EXPECT
 * AHB error response = HRESP == 2'b01 (ERROR).
 * The SV checker validates HRESP; the C side only performs the access.
 * ========================================================================= */
#define PI_AHB_RERR8(addr)   PI__RERR8("AHB",  addr)
#define PI_AHB_RERR16(addr)  PI__RERR16("AHB", addr)
#define PI_AHB_RERR32(addr)  PI__RERR32("AHB", addr)
#define PI_AHB_RERR64(addr)  PI__RERR64("AHB", addr)

#define PI_AHB_WERR8(addr, wdata)   PI__WERR8("AHB",  addr, wdata)
#define PI_AHB_WERR16(addr, wdata)  PI__WERR16("AHB", addr, wdata)
#define PI_AHB_WERR32(addr, wdata)  PI__WERR32("AHB", addr, wdata)
#define PI_AHB_WERR64(addr, wdata)  PI__WERR64("AHB", addr, wdata)

/* =========================================================================
 * WRITE AND CHECK — PI_AHB_WCK<N>
 * Write write_data, read back immediately, verify ALL bits were retained.
 * Detects read-only bits, write-locks, auto-clear behaviour, and CDC lag.
 *
 * WRITE AND CHECK MASKED — PI_AHB_WCKM<N>
 * Same as WCK but only verifies the bits selected by mask.
 * Use when part of the register is read-only, W1C, W1S, or otherwise
 * not directly writable — set those bits to 0 in mask.
 * ========================================================================= */
#define PI_AHB_WCK8(addr, wdata)   PI__WCK8("AHB",  addr, wdata)
#define PI_AHB_WCK16(addr, wdata)  PI__WCK16("AHB", addr, wdata)
#define PI_AHB_WCK32(addr, wdata)  PI__WCK32("AHB", addr, wdata)
#define PI_AHB_WCK64(addr, wdata)  PI__WCK64("AHB", addr, wdata)

#define PI_AHB_WCKM8(addr, wdata, mask)   PI__WCKM8("AHB",  addr, wdata, mask)
#define PI_AHB_WCKM16(addr, wdata, mask)  PI__WCKM16("AHB", addr, wdata, mask)
#define PI_AHB_WCKM32(addr, wdata, mask)  PI__WCKM32("AHB", addr, wdata, mask)
#define PI_AHB_WCKM64(addr, wdata, mask)  PI__WCKM64("AHB", addr, wdata, mask)

/* =========================================================================
 * READ + EXPECT + IGNORE — PI_AHB_REI<N>
 * Naming alias.
 * ========================================================================= */
#define PI_AHB_REI8(addr, exp, cmp)   PI__REI8("AHB",  addr, exp, cmp)
#define PI_AHB_REI16(addr, exp, cmp)  PI__REI16("AHB", addr, exp, cmp)
#define PI_AHB_REI32(addr, exp, cmp)  PI__REI32("AHB", addr, exp, cmp)
#define PI_AHB_REI64(addr, exp, cmp)  PI__REI64("AHB", addr, exp, cmp)

/* =========================================================================
 * WRITE + READBACK + IGNORE — PI_AHB_WRI<N>
 * Naming alias.
 * ========================================================================= */
#define PI_AHB_WRI8(addr, wdata, cmp)   PI__WRI8("AHB",  addr, wdata, cmp)
#define PI_AHB_WRI16(addr, wdata, cmp)  PI__WRI16("AHB", addr, wdata, cmp)
#define PI_AHB_WRI32(addr, wdata, cmp)  PI__WRI32("AHB", addr, wdata, cmp)
#define PI_AHB_WRI64(addr, wdata, cmp)  PI__WRI64("AHB", addr, wdata, cmp)

/* =========================================================================
 * WRITE + READBACK + EXPECT + IGNORE — PI_AHB_WREI<N>
 * Naming alias.
 * ========================================================================= */
#define PI_AHB_WREI8(addr, wdata, exp, cmp)   PI__WREI8("AHB",  addr, wdata, exp, cmp)
#define PI_AHB_WREI16(addr, wdata, exp, cmp)  PI__WREI16("AHB", addr, wdata, exp, cmp)
#define PI_AHB_WREI32(addr, wdata, exp, cmp)  PI__WREI32("AHB", addr, wdata, exp, cmp)
#define PI_AHB_WREI64(addr, wdata, exp, cmp)  PI__WREI64("AHB", addr, wdata, exp, cmp)

/* =========================================================================
 * WRITE + READBACK + MASK + RETAIN — PI_AHB_WRMR<N>
 * Stricter WRM: checks non-writable bits retained original value.
 * ========================================================================= */
#define PI_AHB_WRMR8(addr, wdata, mask)   PI__WRMR8("AHB",  addr, wdata, mask)
#define PI_AHB_WRMR16(addr, wdata, mask)  PI__WRMR16("AHB", addr, wdata, mask)
#define PI_AHB_WRMR32(addr, wdata, mask)  PI__WRMR32("AHB", addr, wdata, mask)
#define PI_AHB_WRMR64(addr, wdata, mask)  PI__WRMR64("AHB", addr, wdata, mask)

/* =========================================================================
 * READ-MODIFY-WRITE + READBACK + EXPECT — PI_AHB_RMWRE<N>
 * ========================================================================= */
#define PI_AHB_RMWRE8(addr, wdata, mask, exp)   PI__RMWRE8("AHB",  addr, wdata, mask, exp)
#define PI_AHB_RMWRE16(addr, wdata, mask, exp)  PI__RMWRE16("AHB", addr, wdata, mask, exp)
#define PI_AHB_RMWRE32(addr, wdata, mask, exp)  PI__RMWRE32("AHB", addr, wdata, mask, exp)
#define PI_AHB_RMWRE64(addr, wdata, mask, exp)  PI__RMWRE64("AHB", addr, wdata, mask, exp)

/* =========================================================================
 * BITWISE AND — PI_AHB_BAND<N>
 * ========================================================================= */
#define PI_AHB_BAND8(addr, mask)   PI__BAND8("AHB",  addr, mask)
#define PI_AHB_BAND16(addr, mask)  PI__BAND16("AHB", addr, mask)
#define PI_AHB_BAND32(addr, mask)  PI__BAND32("AHB", addr, mask)
#define PI_AHB_BAND64(addr, mask)  PI__BAND64("AHB", addr, mask)

/* =========================================================================
 * INFINITE POLL — PI_AHB_POLL<N>
 * ========================================================================= */
#define PI_AHB_POLL8(addr, exp)   PI__POLL8("AHB",  addr, exp)
#define PI_AHB_POLL16(addr, exp)  PI__POLL16("AHB", addr, exp)
#define PI_AHB_POLL32(addr, exp)  PI__POLL32("AHB", addr, exp)
#define PI_AHB_POLL64(addr, exp)  PI__POLL64("AHB", addr, exp)

#define PI_AHB_POLLI8(addr, exp, cmp)   PI__POLLI8("AHB",  addr, exp, cmp)
#define PI_AHB_POLLI16(addr, exp, cmp)  PI__POLLI16("AHB", addr, exp, cmp)
#define PI_AHB_POLLI32(addr, exp, cmp)  PI__POLLI32("AHB", addr, exp, cmp)
#define PI_AHB_POLLI64(addr, exp, cmp)  PI__POLLI64("AHB", addr, exp, cmp)

#endif /* PI_AHB_H */
