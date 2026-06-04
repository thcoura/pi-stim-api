/* SPDX-License-Identifier: Apache-2.0 */
/* Copyright 2026 thcoura */
/*
 * pi_axi4.h — AXI4 register-access macros
 *
 * Wraps every core operation with the "AXI4" bus tag.
 * The "PI" prefix stands for "Programmable Interface".
 * AXI4 error responses:
 *   Write: BRESP == 2'b10 (SLVERR) or 2'b11 (DECERR)
 *   Read : RRESP == 2'b10 (SLVERR) or 2'b11 (DECERR)
 * The SV checker validates all AXI4 handshake rules, burst consistency,
 * ID ordering, WLAST/RLAST placement, address alignment, and X-prop.
 */

#ifndef PI_AXI4_H
#define PI_AXI4_H

#include "pi_reg_core.h"

/* =========================================================================
 * READ
 * ========================================================================= */
#define PI_AXI4_R8(addr, destvar)   PI__R8("AXI4",  addr, destvar)
#define PI_AXI4_R16(addr, destvar)  PI__R16("AXI4", addr, destvar)
#define PI_AXI4_R32(addr, destvar)  PI__R32("AXI4", addr, destvar)
#define PI_AXI4_R64(addr, destvar)  PI__R64("AXI4", addr, destvar)

/* =========================================================================
 * READ + EXPECT
 * ========================================================================= */
#define PI_AXI4_RE8(addr, exp)   PI__RE8("AXI4",  addr, exp)
#define PI_AXI4_RE16(addr, exp)  PI__RE16("AXI4", addr, exp)
#define PI_AXI4_RE32(addr, exp)  PI__RE32("AXI4", addr, exp)
#define PI_AXI4_RE64(addr, exp)  PI__RE64("AXI4", addr, exp)

/* =========================================================================
 * READ + EXPECT + MASK
 * ========================================================================= */
#define PI_AXI4_REM8(addr, exp, mask)   PI__REM8("AXI4",  addr, exp, mask)
#define PI_AXI4_REM16(addr, exp, mask)  PI__REM16("AXI4", addr, exp, mask)
#define PI_AXI4_REM32(addr, exp, mask)  PI__REM32("AXI4", addr, exp, mask)
#define PI_AXI4_REM64(addr, exp, mask)  PI__REM64("AXI4", addr, exp, mask)

/* =========================================================================
 * READ INTO VAR + EXPECT
 * ========================================================================= */
#define PI_AXI4_RRE8(addr, dv, exp)   PI__RRE8("AXI4",  addr, dv, exp)
#define PI_AXI4_RRE16(addr, dv, exp)  PI__RRE16("AXI4", addr, dv, exp)
#define PI_AXI4_RRE32(addr, dv, exp)  PI__RRE32("AXI4", addr, dv, exp)
#define PI_AXI4_RRE64(addr, dv, exp)  PI__RRE64("AXI4", addr, dv, exp)

/* =========================================================================
 * READ INTO VAR + EXPECT + MASK
 * ========================================================================= */
#define PI_AXI4_RREM8(addr, dv, exp, mask)   PI__RREM8("AXI4",  addr, dv, exp, mask)
#define PI_AXI4_RREM16(addr, dv, exp, mask)  PI__RREM16("AXI4", addr, dv, exp, mask)
#define PI_AXI4_RREM32(addr, dv, exp, mask)  PI__RREM32("AXI4", addr, dv, exp, mask)
#define PI_AXI4_RREM64(addr, dv, exp, mask)  PI__RREM64("AXI4", addr, dv, exp, mask)

/* =========================================================================
 * RANGE CHECK — UNSIGNED
 * ========================================================================= */
#define PI_AXI4_RELU8(addr, lo, hi)   PI__RELU8("AXI4",  addr, lo, hi)
#define PI_AXI4_RELU16(addr, lo, hi)  PI__RELU16("AXI4", addr, lo, hi)
#define PI_AXI4_RELU32(addr, lo, hi)  PI__RELU32("AXI4", addr, lo, hi)
#define PI_AXI4_RELU64(addr, lo, hi)  PI__RELU64("AXI4", addr, lo, hi)

/* =========================================================================
 * RANGE CHECK — SIGNED
 * ========================================================================= */
#define PI_AXI4_RELS8(addr, lo, hi)   PI__RELS8("AXI4",  addr, lo, hi)
#define PI_AXI4_RELS16(addr, lo, hi)  PI__RELS16("AXI4", addr, lo, hi)
#define PI_AXI4_RELS32(addr, lo, hi)  PI__RELS32("AXI4", addr, lo, hi)
#define PI_AXI4_RELS64(addr, lo, hi)  PI__RELS64("AXI4", addr, lo, hi)

/* =========================================================================
 * WRITE
 * ========================================================================= */
#define PI_AXI4_W8(addr, wdata)   PI__W8("AXI4",  addr, wdata)
#define PI_AXI4_W16(addr, wdata)  PI__W16("AXI4", addr, wdata)
#define PI_AXI4_W32(addr, wdata)  PI__W32("AXI4", addr, wdata)
#define PI_AXI4_W64(addr, wdata)  PI__W64("AXI4", addr, wdata)

/* =========================================================================
 * WRITE + READBACK
 * ========================================================================= */
#define PI_AXI4_WR8(addr, wdata)   PI__WR8("AXI4",  addr, wdata)
#define PI_AXI4_WR16(addr, wdata)  PI__WR16("AXI4", addr, wdata)
#define PI_AXI4_WR32(addr, wdata)  PI__WR32("AXI4", addr, wdata)
#define PI_AXI4_WR64(addr, wdata)  PI__WR64("AXI4", addr, wdata)

/* =========================================================================
 * WRITE + READBACK + MASK
 * ========================================================================= */
#define PI_AXI4_WRM8(addr, wdata, mask)   PI__WRM8("AXI4",  addr, wdata, mask)
#define PI_AXI4_WRM16(addr, wdata, mask)  PI__WRM16("AXI4", addr, wdata, mask)
#define PI_AXI4_WRM32(addr, wdata, mask)  PI__WRM32("AXI4", addr, wdata, mask)
#define PI_AXI4_WRM64(addr, wdata, mask)  PI__WRM64("AXI4", addr, wdata, mask)

/* =========================================================================
 * WRITE + READBACK + EXPECT
 * ========================================================================= */
#define PI_AXI4_WRE8(addr, wdata, exp)   PI__WRE8("AXI4",  addr, wdata, exp)
#define PI_AXI4_WRE16(addr, wdata, exp)  PI__WRE16("AXI4", addr, wdata, exp)
#define PI_AXI4_WRE32(addr, wdata, exp)  PI__WRE32("AXI4", addr, wdata, exp)
#define PI_AXI4_WRE64(addr, wdata, exp)  PI__WRE64("AXI4", addr, wdata, exp)

/* =========================================================================
 * WRITE + READBACK + EXPECT + MASK
 * ========================================================================= */
#define PI_AXI4_WREM8(addr, wdata, exp, mask)   PI__WREM8("AXI4",  addr, wdata, exp, mask)
#define PI_AXI4_WREM16(addr, wdata, exp, mask)  PI__WREM16("AXI4", addr, wdata, exp, mask)
#define PI_AXI4_WREM32(addr, wdata, exp, mask)  PI__WREM32("AXI4", addr, wdata, exp, mask)
#define PI_AXI4_WREM64(addr, wdata, exp, mask)  PI__WREM64("AXI4", addr, wdata, exp, mask)

/* =========================================================================
 * READ-MODIFY-WRITE
 * ========================================================================= */
#define PI_AXI4_RMW8(addr, wdata, mask)   PI__RMW8("AXI4",  addr, wdata, mask)
#define PI_AXI4_RMW16(addr, wdata, mask)  PI__RMW16("AXI4", addr, wdata, mask)
#define PI_AXI4_RMW32(addr, wdata, mask)  PI__RMW32("AXI4", addr, wdata, mask)
#define PI_AXI4_RMW64(addr, wdata, mask)  PI__RMW64("AXI4", addr, wdata, mask)

/* =========================================================================
 * READ-MODIFY-WRITE + READBACK
 * ========================================================================= */
#define PI_AXI4_RMWR8(addr, wdata, mask)   PI__RMWR8("AXI4",  addr, wdata, mask)
#define PI_AXI4_RMWR16(addr, wdata, mask)  PI__RMWR16("AXI4", addr, wdata, mask)
#define PI_AXI4_RMWR32(addr, wdata, mask)  PI__RMWR32("AXI4", addr, wdata, mask)
#define PI_AXI4_RMWR64(addr, wdata, mask)  PI__RMWR64("AXI4", addr, wdata, mask)

/* =========================================================================
 * POLL UNTIL MATCH
 * ========================================================================= */
#define PI_AXI4_WAIT_RE8(addr, exp, natt)   PI__WAIT_RE8("AXI4",  addr, exp, natt)
#define PI_AXI4_WAIT_RE16(addr, exp, natt)  PI__WAIT_RE16("AXI4", addr, exp, natt)
#define PI_AXI4_WAIT_RE32(addr, exp, natt)  PI__WAIT_RE32("AXI4", addr, exp, natt)
#define PI_AXI4_WAIT_RE64(addr, exp, natt)  PI__WAIT_RE64("AXI4", addr, exp, natt)

#define PI_AXI4_WAIT_REM8(addr, exp, mask, natt)   PI__WAIT_REM8("AXI4",  addr, exp, mask, natt)
#define PI_AXI4_WAIT_REM16(addr, exp, mask, natt)  PI__WAIT_REM16("AXI4", addr, exp, mask, natt)
#define PI_AXI4_WAIT_REM32(addr, exp, mask, natt)  PI__WAIT_REM32("AXI4", addr, exp, mask, natt)
#define PI_AXI4_WAIT_REM64(addr, exp, mask, natt)  PI__WAIT_REM64("AXI4", addr, exp, mask, natt)

/* =========================================================================
 * BIT OPERATIONS
 * ========================================================================= */
#define PI_AXI4_BSET8(addr, mask)   PI__BSET8("AXI4",  addr, mask)
#define PI_AXI4_BSET16(addr, mask)  PI__BSET16("AXI4", addr, mask)
#define PI_AXI4_BSET32(addr, mask)  PI__BSET32("AXI4", addr, mask)
#define PI_AXI4_BSET64(addr, mask)  PI__BSET64("AXI4", addr, mask)

#define PI_AXI4_BCLR8(addr, mask)   PI__BCLR8("AXI4",  addr, mask)
#define PI_AXI4_BCLR16(addr, mask)  PI__BCLR16("AXI4", addr, mask)
#define PI_AXI4_BCLR32(addr, mask)  PI__BCLR32("AXI4", addr, mask)
#define PI_AXI4_BCLR64(addr, mask)  PI__BCLR64("AXI4", addr, mask)

#define PI_AXI4_BINV8(addr, mask)   PI__BINV8("AXI4",  addr, mask)
#define PI_AXI4_BINV16(addr, mask)  PI__BINV16("AXI4", addr, mask)
#define PI_AXI4_BINV32(addr, mask)  PI__BINV32("AXI4", addr, mask)
#define PI_AXI4_BINV64(addr, mask)  PI__BINV64("AXI4", addr, mask)

/* =========================================================================
 * ERROR-RESPONSE EXPECT
 * AXI4 write error = BRESP[1:0] == 2'b10 (SLVERR) or 2'b11 (DECERR).
 * AXI4 read  error = RRESP[1:0] == 2'b10 (SLVERR) or 2'b11 (DECERR).
 * ========================================================================= */
#define PI_AXI4_RERR8(addr)   PI__RERR8("AXI4",  addr)
#define PI_AXI4_RERR16(addr)  PI__RERR16("AXI4", addr)
#define PI_AXI4_RERR32(addr)  PI__RERR32("AXI4", addr)
#define PI_AXI4_RERR64(addr)  PI__RERR64("AXI4", addr)

#define PI_AXI4_WERR8(addr, wdata)   PI__WERR8("AXI4",  addr, wdata)
#define PI_AXI4_WERR16(addr, wdata)  PI__WERR16("AXI4", addr, wdata)
#define PI_AXI4_WERR32(addr, wdata)  PI__WERR32("AXI4", addr, wdata)
#define PI_AXI4_WERR64(addr, wdata)  PI__WERR64("AXI4", addr, wdata)

/* =========================================================================
 * WRITE AND CHECK — PI_AXI4_WCK<N> / PI_AXI4_WCKM<N>
 * AXI4 note: On AXI4 the write response (BVALID/BREADY handshake) must
 * complete before the read address is issued.  The C-side write is a
 * blocking memory store followed by a blocking memory load; the processor's
 * store-buffer and the interconnect ensure ordering.  If your system
 * requires explicit barriers between writes and reads, add a data
 * synchronisation barrier in the C code before calling WCK.
 * ========================================================================= */
#define PI_AXI4_WCK8(addr, wdata)   PI__WCK8("AXI4",  addr, wdata)
#define PI_AXI4_WCK16(addr, wdata)  PI__WCK16("AXI4", addr, wdata)
#define PI_AXI4_WCK32(addr, wdata)  PI__WCK32("AXI4", addr, wdata)
#define PI_AXI4_WCK64(addr, wdata)  PI__WCK64("AXI4", addr, wdata)

#define PI_AXI4_WCKM8(addr, wdata, mask)   PI__WCKM8("AXI4",  addr, wdata, mask)
#define PI_AXI4_WCKM16(addr, wdata, mask)  PI__WCKM16("AXI4", addr, wdata, mask)
#define PI_AXI4_WCKM32(addr, wdata, mask)  PI__WCKM32("AXI4", addr, wdata, mask)
#define PI_AXI4_WCKM64(addr, wdata, mask)  PI__WCKM64("AXI4", addr, wdata, mask)

/* =========================================================================
 * READ + EXPECT + IGNORE — PI_AXI4_REI<N>
 * Naming alias.
 * ========================================================================= */
#define PI_AXI4_REI8(addr, exp, cmp)   PI__REI8("AXI4",  addr, exp, cmp)
#define PI_AXI4_REI16(addr, exp, cmp)  PI__REI16("AXI4", addr, exp, cmp)
#define PI_AXI4_REI32(addr, exp, cmp)  PI__REI32("AXI4", addr, exp, cmp)
#define PI_AXI4_REI64(addr, exp, cmp)  PI__REI64("AXI4", addr, exp, cmp)

/* =========================================================================
 * WRITE + READBACK + IGNORE — PI_AXI4_WRI<N>
 * Naming alias.
 * ========================================================================= */
#define PI_AXI4_WRI8(addr, wdata, cmp)   PI__WRI8("AXI4",  addr, wdata, cmp)
#define PI_AXI4_WRI16(addr, wdata, cmp)  PI__WRI16("AXI4", addr, wdata, cmp)
#define PI_AXI4_WRI32(addr, wdata, cmp)  PI__WRI32("AXI4", addr, wdata, cmp)
#define PI_AXI4_WRI64(addr, wdata, cmp)  PI__WRI64("AXI4", addr, wdata, cmp)

/* =========================================================================
 * WRITE + READBACK + EXPECT + IGNORE — PI_AXI4_WREI<N>
 * Naming alias.
 * ========================================================================= */
#define PI_AXI4_WREI8(addr, wdata, exp, cmp)   PI__WREI8("AXI4",  addr, wdata, exp, cmp)
#define PI_AXI4_WREI16(addr, wdata, exp, cmp)  PI__WREI16("AXI4", addr, wdata, exp, cmp)
#define PI_AXI4_WREI32(addr, wdata, exp, cmp)  PI__WREI32("AXI4", addr, wdata, exp, cmp)
#define PI_AXI4_WREI64(addr, wdata, exp, cmp)  PI__WREI64("AXI4", addr, wdata, exp, cmp)

/* =========================================================================
 * WRITE + READBACK + MASK + RETAIN — PI_AXI4_WRMR<N>
 * Stricter WRM: checks non-writable bits retained original value.
 * ========================================================================= */
#define PI_AXI4_WRMR8(addr, wdata, mask)   PI__WRMR8("AXI4",  addr, wdata, mask)
#define PI_AXI4_WRMR16(addr, wdata, mask)  PI__WRMR16("AXI4", addr, wdata, mask)
#define PI_AXI4_WRMR32(addr, wdata, mask)  PI__WRMR32("AXI4", addr, wdata, mask)
#define PI_AXI4_WRMR64(addr, wdata, mask)  PI__WRMR64("AXI4", addr, wdata, mask)

/* =========================================================================
 * READ-MODIFY-WRITE + READBACK + EXPECT — PI_AXI4_RMWRE<N>
 * ========================================================================= */
#define PI_AXI4_RMWRE8(addr, wdata, mask, exp)   PI__RMWRE8("AXI4",  addr, wdata, mask, exp)
#define PI_AXI4_RMWRE16(addr, wdata, mask, exp)  PI__RMWRE16("AXI4", addr, wdata, mask, exp)
#define PI_AXI4_RMWRE32(addr, wdata, mask, exp)  PI__RMWRE32("AXI4", addr, wdata, mask, exp)
#define PI_AXI4_RMWRE64(addr, wdata, mask, exp)  PI__RMWRE64("AXI4", addr, wdata, mask, exp)

/* =========================================================================
 * BITWISE AND — PI_AXI4_BAND<N>
 * ========================================================================= */
#define PI_AXI4_BAND8(addr, mask)   PI__BAND8("AXI4",  addr, mask)
#define PI_AXI4_BAND16(addr, mask)  PI__BAND16("AXI4", addr, mask)
#define PI_AXI4_BAND32(addr, mask)  PI__BAND32("AXI4", addr, mask)
#define PI_AXI4_BAND64(addr, mask)  PI__BAND64("AXI4", addr, mask)

/* =========================================================================
 * INFINITE POLL — PI_AXI4_POLL<N>
 * ========================================================================= */
#define PI_AXI4_POLL8(addr, exp)   PI__POLL8("AXI4",  addr, exp)
#define PI_AXI4_POLL16(addr, exp)  PI__POLL16("AXI4", addr, exp)
#define PI_AXI4_POLL32(addr, exp)  PI__POLL32("AXI4", addr, exp)
#define PI_AXI4_POLL64(addr, exp)  PI__POLL64("AXI4", addr, exp)

#define PI_AXI4_POLLI8(addr, exp, cmp)   PI__POLLI8("AXI4",  addr, exp, cmp)
#define PI_AXI4_POLLI16(addr, exp, cmp)  PI__POLLI16("AXI4", addr, exp, cmp)
#define PI_AXI4_POLLI32(addr, exp, cmp)  PI__POLLI32("AXI4", addr, exp, cmp)
#define PI_AXI4_POLLI64(addr, exp, cmp)  PI__POLLI64("AXI4", addr, exp, cmp)

#endif /* PI_AXI4_H */
