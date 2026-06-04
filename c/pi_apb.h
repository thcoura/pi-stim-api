/* SPDX-License-Identifier: Apache-2.0 */
/* Copyright 2026 thcoura */
/*
 * pi_apb.h — APB register-access macros
 *
 * Wraps every core operation with the "APB" bus tag.
 * APB error response = PSLVERR == 1 (checked on the SV side).
 * APB is a single-master peripheral bus; there is no arbitration.
 * Addresses are typically 10-bit to 32-bit and data 8-bit to 32-bit.
 *
 * The "PI" prefix stands for "Programmable Interface".
 */

#ifndef PI_APB_H
#define PI_APB_H

#include "pi_reg_core.h"

/* =========================================================================
 * READ
 * ========================================================================= */
#define PI_APB_R8(addr, destvar)   PI__R8("APB",  addr, destvar)
#define PI_APB_R16(addr, destvar)  PI__R16("APB", addr, destvar)
#define PI_APB_R32(addr, destvar)  PI__R32("APB", addr, destvar)
#define PI_APB_R64(addr, destvar)  PI__R64("APB", addr, destvar)

/* =========================================================================
 * READ + EXPECT
 * ========================================================================= */
#define PI_APB_RE8(addr, exp)   PI__RE8("APB",  addr, exp)
#define PI_APB_RE16(addr, exp)  PI__RE16("APB", addr, exp)
#define PI_APB_RE32(addr, exp)  PI__RE32("APB", addr, exp)
#define PI_APB_RE64(addr, exp)  PI__RE64("APB", addr, exp)

/* =========================================================================
 * READ + EXPECT + MASK
 * ========================================================================= */
#define PI_APB_REM8(addr, exp, mask)   PI__REM8("APB",  addr, exp, mask)
#define PI_APB_REM16(addr, exp, mask)  PI__REM16("APB", addr, exp, mask)
#define PI_APB_REM32(addr, exp, mask)  PI__REM32("APB", addr, exp, mask)
#define PI_APB_REM64(addr, exp, mask)  PI__REM64("APB", addr, exp, mask)

/* =========================================================================
 * READ INTO VAR + EXPECT
 * ========================================================================= */
#define PI_APB_RRE8(addr, dv, exp)   PI__RRE8("APB",  addr, dv, exp)
#define PI_APB_RRE16(addr, dv, exp)  PI__RRE16("APB", addr, dv, exp)
#define PI_APB_RRE32(addr, dv, exp)  PI__RRE32("APB", addr, dv, exp)
#define PI_APB_RRE64(addr, dv, exp)  PI__RRE64("APB", addr, dv, exp)

/* =========================================================================
 * READ INTO VAR + EXPECT + MASK
 * ========================================================================= */
#define PI_APB_RREM8(addr, dv, exp, mask)   PI__RREM8("APB",  addr, dv, exp, mask)
#define PI_APB_RREM16(addr, dv, exp, mask)  PI__RREM16("APB", addr, dv, exp, mask)
#define PI_APB_RREM32(addr, dv, exp, mask)  PI__RREM32("APB", addr, dv, exp, mask)
#define PI_APB_RREM64(addr, dv, exp, mask)  PI__RREM64("APB", addr, dv, exp, mask)

/* =========================================================================
 * RANGE CHECK — UNSIGNED
 * ========================================================================= */
#define PI_APB_RELU8(addr, lo, hi)   PI__RELU8("APB",  addr, lo, hi)
#define PI_APB_RELU16(addr, lo, hi)  PI__RELU16("APB", addr, lo, hi)
#define PI_APB_RELU32(addr, lo, hi)  PI__RELU32("APB", addr, lo, hi)
#define PI_APB_RELU64(addr, lo, hi)  PI__RELU64("APB", addr, lo, hi)

/* =========================================================================
 * RANGE CHECK — SIGNED
 * ========================================================================= */
#define PI_APB_RELS8(addr, lo, hi)   PI__RELS8("APB",  addr, lo, hi)
#define PI_APB_RELS16(addr, lo, hi)  PI__RELS16("APB", addr, lo, hi)
#define PI_APB_RELS32(addr, lo, hi)  PI__RELS32("APB", addr, lo, hi)
#define PI_APB_RELS64(addr, lo, hi)  PI__RELS64("APB", addr, lo, hi)

/* =========================================================================
 * WRITE
 * ========================================================================= */
#define PI_APB_W8(addr, wdata)   PI__W8("APB",  addr, wdata)
#define PI_APB_W16(addr, wdata)  PI__W16("APB", addr, wdata)
#define PI_APB_W32(addr, wdata)  PI__W32("APB", addr, wdata)
#define PI_APB_W64(addr, wdata)  PI__W64("APB", addr, wdata)

/* =========================================================================
 * WRITE + READBACK
 * ========================================================================= */
#define PI_APB_WR8(addr, wdata)   PI__WR8("APB",  addr, wdata)
#define PI_APB_WR16(addr, wdata)  PI__WR16("APB", addr, wdata)
#define PI_APB_WR32(addr, wdata)  PI__WR32("APB", addr, wdata)
#define PI_APB_WR64(addr, wdata)  PI__WR64("APB", addr, wdata)

/* =========================================================================
 * WRITE + READBACK + MASK
 * ========================================================================= */
#define PI_APB_WRM8(addr, wdata, mask)   PI__WRM8("APB",  addr, wdata, mask)
#define PI_APB_WRM16(addr, wdata, mask)  PI__WRM16("APB", addr, wdata, mask)
#define PI_APB_WRM32(addr, wdata, mask)  PI__WRM32("APB", addr, wdata, mask)
#define PI_APB_WRM64(addr, wdata, mask)  PI__WRM64("APB", addr, wdata, mask)

/* =========================================================================
 * WRITE + READBACK + EXPECT
 * ========================================================================= */
#define PI_APB_WRE8(addr, wdata, exp)   PI__WRE8("APB",  addr, wdata, exp)
#define PI_APB_WRE16(addr, wdata, exp)  PI__WRE16("APB", addr, wdata, exp)
#define PI_APB_WRE32(addr, wdata, exp)  PI__WRE32("APB", addr, wdata, exp)
#define PI_APB_WRE64(addr, wdata, exp)  PI__WRE64("APB", addr, wdata, exp)

/* =========================================================================
 * WRITE + READBACK + EXPECT + MASK
 * ========================================================================= */
#define PI_APB_WREM8(addr, wdata, exp, mask)   PI__WREM8("APB",  addr, wdata, exp, mask)
#define PI_APB_WREM16(addr, wdata, exp, mask)  PI__WREM16("APB", addr, wdata, exp, mask)
#define PI_APB_WREM32(addr, wdata, exp, mask)  PI__WREM32("APB", addr, wdata, exp, mask)
#define PI_APB_WREM64(addr, wdata, exp, mask)  PI__WREM64("APB", addr, wdata, exp, mask)

/* =========================================================================
 * READ-MODIFY-WRITE
 * ========================================================================= */
#define PI_APB_RMW8(addr, wdata, mask)   PI__RMW8("APB",  addr, wdata, mask)
#define PI_APB_RMW16(addr, wdata, mask)  PI__RMW16("APB", addr, wdata, mask)
#define PI_APB_RMW32(addr, wdata, mask)  PI__RMW32("APB", addr, wdata, mask)
#define PI_APB_RMW64(addr, wdata, mask)  PI__RMW64("APB", addr, wdata, mask)

/* =========================================================================
 * READ-MODIFY-WRITE + READBACK
 * ========================================================================= */
#define PI_APB_RMWR8(addr, wdata, mask)   PI__RMWR8("APB",  addr, wdata, mask)
#define PI_APB_RMWR16(addr, wdata, mask)  PI__RMWR16("APB", addr, wdata, mask)
#define PI_APB_RMWR32(addr, wdata, mask)  PI__RMWR32("APB", addr, wdata, mask)
#define PI_APB_RMWR64(addr, wdata, mask)  PI__RMWR64("APB", addr, wdata, mask)

/* =========================================================================
 * POLL UNTIL MATCH
 * ========================================================================= */
#define PI_APB_WAIT_RE8(addr, exp, natt)   PI__WAIT_RE8("APB",  addr, exp, natt)
#define PI_APB_WAIT_RE16(addr, exp, natt)  PI__WAIT_RE16("APB", addr, exp, natt)
#define PI_APB_WAIT_RE32(addr, exp, natt)  PI__WAIT_RE32("APB", addr, exp, natt)
#define PI_APB_WAIT_RE64(addr, exp, natt)  PI__WAIT_RE64("APB", addr, exp, natt)

#define PI_APB_WAIT_REM8(addr, exp, mask, natt)   PI__WAIT_REM8("APB",  addr, exp, mask, natt)
#define PI_APB_WAIT_REM16(addr, exp, mask, natt)  PI__WAIT_REM16("APB", addr, exp, mask, natt)
#define PI_APB_WAIT_REM32(addr, exp, mask, natt)  PI__WAIT_REM32("APB", addr, exp, mask, natt)
#define PI_APB_WAIT_REM64(addr, exp, mask, natt)  PI__WAIT_REM64("APB", addr, exp, mask, natt)

/* =========================================================================
 * BIT OPERATIONS
 * ========================================================================= */
#define PI_APB_BSET8(addr, mask)   PI__BSET8("APB",  addr, mask)
#define PI_APB_BSET16(addr, mask)  PI__BSET16("APB", addr, mask)
#define PI_APB_BSET32(addr, mask)  PI__BSET32("APB", addr, mask)
#define PI_APB_BSET64(addr, mask)  PI__BSET64("APB", addr, mask)

#define PI_APB_BCLR8(addr, mask)   PI__BCLR8("APB",  addr, mask)
#define PI_APB_BCLR16(addr, mask)  PI__BCLR16("APB", addr, mask)
#define PI_APB_BCLR32(addr, mask)  PI__BCLR32("APB", addr, mask)
#define PI_APB_BCLR64(addr, mask)  PI__BCLR64("APB", addr, mask)

#define PI_APB_BINV8(addr, mask)   PI__BINV8("APB",  addr, mask)
#define PI_APB_BINV16(addr, mask)  PI__BINV16("APB", addr, mask)
#define PI_APB_BINV32(addr, mask)  PI__BINV32("APB", addr, mask)
#define PI_APB_BINV64(addr, mask)  PI__BINV64("APB", addr, mask)

/* =========================================================================
 * ERROR-RESPONSE EXPECT
 * APB error response = PSLVERR == 1 on the access cycle.
 * ========================================================================= */
#define PI_APB_RERR8(addr)   PI__RERR8("APB",  addr)
#define PI_APB_RERR16(addr)  PI__RERR16("APB", addr)
#define PI_APB_RERR32(addr)  PI__RERR32("APB", addr)
#define PI_APB_RERR64(addr)  PI__RERR64("APB", addr)

#define PI_APB_WERR8(addr, wdata)   PI__WERR8("APB",  addr, wdata)
#define PI_APB_WERR16(addr, wdata)  PI__WERR16("APB", addr, wdata)
#define PI_APB_WERR32(addr, wdata)  PI__WERR32("APB", addr, wdata)
#define PI_APB_WERR64(addr, wdata)  PI__WERR64("APB", addr, wdata)

/* =========================================================================
 * WRITE AND CHECK — PI_APB_WCK<N> / PI_APB_WCKM<N>
 * APB note: PREADY may insert wait states between write and readback.
 * The C macro performs both accesses sequentially; the SV protocol checker
 * ensures PREADY/PSLVERR are correct for each transfer independently.
 * ========================================================================= */
#define PI_APB_WCK8(addr, wdata)   PI__WCK8("APB",  addr, wdata)
#define PI_APB_WCK16(addr, wdata)  PI__WCK16("APB", addr, wdata)
#define PI_APB_WCK32(addr, wdata)  PI__WCK32("APB", addr, wdata)
#define PI_APB_WCK64(addr, wdata)  PI__WCK64("APB", addr, wdata)

#define PI_APB_WCKM8(addr, wdata, mask)   PI__WCKM8("APB",  addr, wdata, mask)
#define PI_APB_WCKM16(addr, wdata, mask)  PI__WCKM16("APB", addr, wdata, mask)
#define PI_APB_WCKM32(addr, wdata, mask)  PI__WCKM32("APB", addr, wdata, mask)
#define PI_APB_WCKM64(addr, wdata, mask)  PI__WCKM64("APB", addr, wdata, mask)

/* =========================================================================
 * READ + EXPECT + IGNORE — PI_APB_REI<N>
 * Naming alias.
 * ========================================================================= */
#define PI_APB_REI8(addr, exp, cmp)   PI__REI8("APB",  addr, exp, cmp)
#define PI_APB_REI16(addr, exp, cmp)  PI__REI16("APB", addr, exp, cmp)
#define PI_APB_REI32(addr, exp, cmp)  PI__REI32("APB", addr, exp, cmp)
#define PI_APB_REI64(addr, exp, cmp)  PI__REI64("APB", addr, exp, cmp)

/* =========================================================================
 * WRITE + READBACK + IGNORE — PI_APB_WRI<N>
 * Naming alias.
 * ========================================================================= */
#define PI_APB_WRI8(addr, wdata, cmp)   PI__WRI8("APB",  addr, wdata, cmp)
#define PI_APB_WRI16(addr, wdata, cmp)  PI__WRI16("APB", addr, wdata, cmp)
#define PI_APB_WRI32(addr, wdata, cmp)  PI__WRI32("APB", addr, wdata, cmp)
#define PI_APB_WRI64(addr, wdata, cmp)  PI__WRI64("APB", addr, wdata, cmp)

/* =========================================================================
 * WRITE + READBACK + EXPECT + IGNORE — PI_APB_WREI<N>
 * Naming alias.
 * ========================================================================= */
#define PI_APB_WREI8(addr, wdata, exp, cmp)   PI__WREI8("APB",  addr, wdata, exp, cmp)
#define PI_APB_WREI16(addr, wdata, exp, cmp)  PI__WREI16("APB", addr, wdata, exp, cmp)
#define PI_APB_WREI32(addr, wdata, exp, cmp)  PI__WREI32("APB", addr, wdata, exp, cmp)
#define PI_APB_WREI64(addr, wdata, exp, cmp)  PI__WREI64("APB", addr, wdata, exp, cmp)

/* =========================================================================
 * WRITE + READBACK + MASK + RETAIN — PI_APB_WRMR<N>
 * Stricter WRM: checks non-writable bits retained original value.
 * ========================================================================= */
#define PI_APB_WRMR8(addr, wdata, mask)   PI__WRMR8("APB",  addr, wdata, mask)
#define PI_APB_WRMR16(addr, wdata, mask)  PI__WRMR16("APB", addr, wdata, mask)
#define PI_APB_WRMR32(addr, wdata, mask)  PI__WRMR32("APB", addr, wdata, mask)
#define PI_APB_WRMR64(addr, wdata, mask)  PI__WRMR64("APB", addr, wdata, mask)

/* =========================================================================
 * READ-MODIFY-WRITE + READBACK + EXPECT — PI_APB_RMWRE<N>
 * ========================================================================= */
#define PI_APB_RMWRE8(addr, wdata, mask, exp)   PI__RMWRE8("APB",  addr, wdata, mask, exp)
#define PI_APB_RMWRE16(addr, wdata, mask, exp)  PI__RMWRE16("APB", addr, wdata, mask, exp)
#define PI_APB_RMWRE32(addr, wdata, mask, exp)  PI__RMWRE32("APB", addr, wdata, mask, exp)
#define PI_APB_RMWRE64(addr, wdata, mask, exp)  PI__RMWRE64("APB", addr, wdata, mask, exp)

/* =========================================================================
 * BITWISE AND — PI_APB_BAND<N>
 * ========================================================================= */
#define PI_APB_BAND8(addr, mask)   PI__BAND8("APB",  addr, mask)
#define PI_APB_BAND16(addr, mask)  PI__BAND16("APB", addr, mask)
#define PI_APB_BAND32(addr, mask)  PI__BAND32("APB", addr, mask)
#define PI_APB_BAND64(addr, mask)  PI__BAND64("APB", addr, mask)

/* =========================================================================
 * INFINITE POLL — PI_APB_POLL<N>
 * ========================================================================= */
#define PI_APB_POLL8(addr, exp)   PI__POLL8("APB",  addr, exp)
#define PI_APB_POLL16(addr, exp)  PI__POLL16("APB", addr, exp)
#define PI_APB_POLL32(addr, exp)  PI__POLL32("APB", addr, exp)
#define PI_APB_POLL64(addr, exp)  PI__POLL64("APB", addr, exp)

#define PI_APB_POLLI8(addr, exp, cmp)   PI__POLLI8("APB",  addr, exp, cmp)
#define PI_APB_POLLI16(addr, exp, cmp)  PI__POLLI16("APB", addr, exp, cmp)
#define PI_APB_POLLI32(addr, exp, cmp)  PI__POLLI32("APB", addr, exp, cmp)
#define PI_APB_POLLI64(addr, exp, cmp)  PI__POLLI64("APB", addr, exp, cmp)

#endif /* PI_APB_H */
