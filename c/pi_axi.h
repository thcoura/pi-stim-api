/* SPDX-License-Identifier: Apache-2.0 */
/* Copyright 2026 thcoura */
/*
 * pi_axi.h — AXI3 register-access macros  (AXI protocol, version 3)
 *
 * AXI3 differs from AXI4 in burst length encoding (AWLEN/ARLEN[3:0]),
 * WID field on the write-data channel, and no AWREGION/ARREGION.
 * Error response semantics are the same as AXI4 (SLVERR / DECERR).
 * The "PI" prefix stands for "Programmable Interface".
 */

#ifndef PI_AXI_H
#define PI_AXI_H

#include "pi_reg_core.h"

/* =========================================================================
 * READ
 * ========================================================================= */
#define PI_AXI_R8(addr, destvar)   PI__R8("AXI",  addr, destvar)
#define PI_AXI_R16(addr, destvar)  PI__R16("AXI", addr, destvar)
#define PI_AXI_R32(addr, destvar)  PI__R32("AXI", addr, destvar)
#define PI_AXI_R64(addr, destvar)  PI__R64("AXI", addr, destvar)

#define PI_AXI_RE8(addr, exp)   PI__RE8("AXI",  addr, exp)
#define PI_AXI_RE16(addr, exp)  PI__RE16("AXI", addr, exp)
#define PI_AXI_RE32(addr, exp)  PI__RE32("AXI", addr, exp)
#define PI_AXI_RE64(addr, exp)  PI__RE64("AXI", addr, exp)

#define PI_AXI_REM8(addr, exp, mask)   PI__REM8("AXI",  addr, exp, mask)
#define PI_AXI_REM16(addr, exp, mask)  PI__REM16("AXI", addr, exp, mask)
#define PI_AXI_REM32(addr, exp, mask)  PI__REM32("AXI", addr, exp, mask)
#define PI_AXI_REM64(addr, exp, mask)  PI__REM64("AXI", addr, exp, mask)

#define PI_AXI_RRE8(addr, dv, exp)   PI__RRE8("AXI",  addr, dv, exp)
#define PI_AXI_RRE16(addr, dv, exp)  PI__RRE16("AXI", addr, dv, exp)
#define PI_AXI_RRE32(addr, dv, exp)  PI__RRE32("AXI", addr, dv, exp)
#define PI_AXI_RRE64(addr, dv, exp)  PI__RRE64("AXI", addr, dv, exp)

#define PI_AXI_RREM8(addr, dv, exp, mask)   PI__RREM8("AXI",  addr, dv, exp, mask)
#define PI_AXI_RREM16(addr, dv, exp, mask)  PI__RREM16("AXI", addr, dv, exp, mask)
#define PI_AXI_RREM32(addr, dv, exp, mask)  PI__RREM32("AXI", addr, dv, exp, mask)
#define PI_AXI_RREM64(addr, dv, exp, mask)  PI__RREM64("AXI", addr, dv, exp, mask)

#define PI_AXI_RELU8(addr, lo, hi)   PI__RELU8("AXI",  addr, lo, hi)
#define PI_AXI_RELU16(addr, lo, hi)  PI__RELU16("AXI", addr, lo, hi)
#define PI_AXI_RELU32(addr, lo, hi)  PI__RELU32("AXI", addr, lo, hi)
#define PI_AXI_RELU64(addr, lo, hi)  PI__RELU64("AXI", addr, lo, hi)

#define PI_AXI_RELS8(addr, lo, hi)   PI__RELS8("AXI",  addr, lo, hi)
#define PI_AXI_RELS16(addr, lo, hi)  PI__RELS16("AXI", addr, lo, hi)
#define PI_AXI_RELS32(addr, lo, hi)  PI__RELS32("AXI", addr, lo, hi)
#define PI_AXI_RELS64(addr, lo, hi)  PI__RELS64("AXI", addr, lo, hi)

/* =========================================================================
 * WRITE
 * ========================================================================= */
#define PI_AXI_W8(addr, wdata)   PI__W8("AXI",  addr, wdata)
#define PI_AXI_W16(addr, wdata)  PI__W16("AXI", addr, wdata)
#define PI_AXI_W32(addr, wdata)  PI__W32("AXI", addr, wdata)
#define PI_AXI_W64(addr, wdata)  PI__W64("AXI", addr, wdata)

#define PI_AXI_WR8(addr, wdata)   PI__WR8("AXI",  addr, wdata)
#define PI_AXI_WR16(addr, wdata)  PI__WR16("AXI", addr, wdata)
#define PI_AXI_WR32(addr, wdata)  PI__WR32("AXI", addr, wdata)
#define PI_AXI_WR64(addr, wdata)  PI__WR64("AXI", addr, wdata)

#define PI_AXI_WRM8(addr, wdata, mask)   PI__WRM8("AXI",  addr, wdata, mask)
#define PI_AXI_WRM16(addr, wdata, mask)  PI__WRM16("AXI", addr, wdata, mask)
#define PI_AXI_WRM32(addr, wdata, mask)  PI__WRM32("AXI", addr, wdata, mask)
#define PI_AXI_WRM64(addr, wdata, mask)  PI__WRM64("AXI", addr, wdata, mask)

#define PI_AXI_WRE8(addr, wdata, exp)   PI__WRE8("AXI",  addr, wdata, exp)
#define PI_AXI_WRE16(addr, wdata, exp)  PI__WRE16("AXI", addr, wdata, exp)
#define PI_AXI_WRE32(addr, wdata, exp)  PI__WRE32("AXI", addr, wdata, exp)
#define PI_AXI_WRE64(addr, wdata, exp)  PI__WRE64("AXI", addr, wdata, exp)

#define PI_AXI_WREM8(addr, wdata, exp, mask)   PI__WREM8("AXI",  addr, wdata, exp, mask)
#define PI_AXI_WREM16(addr, wdata, exp, mask)  PI__WREM16("AXI", addr, wdata, exp, mask)
#define PI_AXI_WREM32(addr, wdata, exp, mask)  PI__WREM32("AXI", addr, wdata, exp, mask)
#define PI_AXI_WREM64(addr, wdata, exp, mask)  PI__WREM64("AXI", addr, wdata, exp, mask)

#define PI_AXI_RMW8(addr, wdata, mask)   PI__RMW8("AXI",  addr, wdata, mask)
#define PI_AXI_RMW16(addr, wdata, mask)  PI__RMW16("AXI", addr, wdata, mask)
#define PI_AXI_RMW32(addr, wdata, mask)  PI__RMW32("AXI", addr, wdata, mask)
#define PI_AXI_RMW64(addr, wdata, mask)  PI__RMW64("AXI", addr, wdata, mask)

#define PI_AXI_RMWR8(addr, wdata, mask)   PI__RMWR8("AXI",  addr, wdata, mask)
#define PI_AXI_RMWR16(addr, wdata, mask)  PI__RMWR16("AXI", addr, wdata, mask)
#define PI_AXI_RMWR32(addr, wdata, mask)  PI__RMWR32("AXI", addr, wdata, mask)
#define PI_AXI_RMWR64(addr, wdata, mask)  PI__RMWR64("AXI", addr, wdata, mask)

/* =========================================================================
 * POLL UNTIL MATCH
 * ========================================================================= */
#define PI_AXI_WAIT_RE8(addr, exp, natt)   PI__WAIT_RE8("AXI",  addr, exp, natt)
#define PI_AXI_WAIT_RE16(addr, exp, natt)  PI__WAIT_RE16("AXI", addr, exp, natt)
#define PI_AXI_WAIT_RE32(addr, exp, natt)  PI__WAIT_RE32("AXI", addr, exp, natt)
#define PI_AXI_WAIT_RE64(addr, exp, natt)  PI__WAIT_RE64("AXI", addr, exp, natt)

#define PI_AXI_WAIT_REM8(addr, exp, mask, natt)   PI__WAIT_REM8("AXI",  addr, exp, mask, natt)
#define PI_AXI_WAIT_REM16(addr, exp, mask, natt)  PI__WAIT_REM16("AXI", addr, exp, mask, natt)
#define PI_AXI_WAIT_REM32(addr, exp, mask, natt)  PI__WAIT_REM32("AXI", addr, exp, mask, natt)
#define PI_AXI_WAIT_REM64(addr, exp, mask, natt)  PI__WAIT_REM64("AXI", addr, exp, mask, natt)

/* =========================================================================
 * BIT OPERATIONS
 * ========================================================================= */
#define PI_AXI_BSET8(addr, mask)   PI__BSET8("AXI",  addr, mask)
#define PI_AXI_BSET16(addr, mask)  PI__BSET16("AXI", addr, mask)
#define PI_AXI_BSET32(addr, mask)  PI__BSET32("AXI", addr, mask)
#define PI_AXI_BSET64(addr, mask)  PI__BSET64("AXI", addr, mask)

#define PI_AXI_BCLR8(addr, mask)   PI__BCLR8("AXI",  addr, mask)
#define PI_AXI_BCLR16(addr, mask)  PI__BCLR16("AXI", addr, mask)
#define PI_AXI_BCLR32(addr, mask)  PI__BCLR32("AXI", addr, mask)
#define PI_AXI_BCLR64(addr, mask)  PI__BCLR64("AXI", addr, mask)

#define PI_AXI_BINV8(addr, mask)   PI__BINV8("AXI",  addr, mask)
#define PI_AXI_BINV16(addr, mask)  PI__BINV16("AXI", addr, mask)
#define PI_AXI_BINV32(addr, mask)  PI__BINV32("AXI", addr, mask)
#define PI_AXI_BINV64(addr, mask)  PI__BINV64("AXI", addr, mask)

/* =========================================================================
 * ERROR-RESPONSE EXPECT
 * ========================================================================= */
#define PI_AXI_RERR8(addr)   PI__RERR8("AXI",  addr)
#define PI_AXI_RERR16(addr)  PI__RERR16("AXI", addr)
#define PI_AXI_RERR32(addr)  PI__RERR32("AXI", addr)
#define PI_AXI_RERR64(addr)  PI__RERR64("AXI", addr)

#define PI_AXI_WERR8(addr, wdata)   PI__WERR8("AXI",  addr, wdata)
#define PI_AXI_WERR16(addr, wdata)  PI__WERR16("AXI", addr, wdata)
#define PI_AXI_WERR32(addr, wdata)  PI__WERR32("AXI", addr, wdata)
#define PI_AXI_WERR64(addr, wdata)  PI__WERR64("AXI", addr, wdata)

/* =========================================================================
 * WRITE AND CHECK — PI_AXI_WCK<N> / PI_AXI_WCKM<N>
 * AXI3 note: write and read use independent channels.  The write
 * (AW+W+B) must complete (BVALID sampled) before the read (AR+R) begins.
 * The C macro enforces this order; the SV checker validates each channel.
 * ========================================================================= */
#define PI_AXI_WCK8(addr, wdata)   PI__WCK8("AXI",  addr, wdata)
#define PI_AXI_WCK16(addr, wdata)  PI__WCK16("AXI", addr, wdata)
#define PI_AXI_WCK32(addr, wdata)  PI__WCK32("AXI", addr, wdata)
#define PI_AXI_WCK64(addr, wdata)  PI__WCK64("AXI", addr, wdata)

#define PI_AXI_WCKM8(addr, wdata, mask)   PI__WCKM8("AXI",  addr, wdata, mask)
#define PI_AXI_WCKM16(addr, wdata, mask)  PI__WCKM16("AXI", addr, wdata, mask)
#define PI_AXI_WCKM32(addr, wdata, mask)  PI__WCKM32("AXI", addr, wdata, mask)
#define PI_AXI_WCKM64(addr, wdata, mask)  PI__WCKM64("AXI", addr, wdata, mask)

/* =========================================================================
 * READ + EXPECT + IGNORE
 * ========================================================================= */
#define PI_AXI_REI8(addr, exp, cmp)   PI__REI8("AXI",  addr, exp, cmp)
#define PI_AXI_REI16(addr, exp, cmp)  PI__REI16("AXI", addr, exp, cmp)
#define PI_AXI_REI32(addr, exp, cmp)  PI__REI32("AXI", addr, exp, cmp)
#define PI_AXI_REI64(addr, exp, cmp)  PI__REI64("AXI", addr, exp, cmp)

/* =========================================================================
 * WRITE + READBACK + IGNORE
 * ========================================================================= */
#define PI_AXI_WRI8(addr, wdata, cmp)   PI__WRI8("AXI",  addr, wdata, cmp)
#define PI_AXI_WRI16(addr, wdata, cmp)  PI__WRI16("AXI", addr, wdata, cmp)
#define PI_AXI_WRI32(addr, wdata, cmp)  PI__WRI32("AXI", addr, wdata, cmp)
#define PI_AXI_WRI64(addr, wdata, cmp)  PI__WRI64("AXI", addr, wdata, cmp)

/* =========================================================================
 * WRITE + READBACK + EXPECT + IGNORE
 * ========================================================================= */
#define PI_AXI_WREI8(addr, wdata, exp, cmp)   PI__WREI8("AXI",  addr, wdata, exp, cmp)
#define PI_AXI_WREI16(addr, wdata, exp, cmp)  PI__WREI16("AXI", addr, wdata, exp, cmp)
#define PI_AXI_WREI32(addr, wdata, exp, cmp)  PI__WREI32("AXI", addr, wdata, exp, cmp)
#define PI_AXI_WREI64(addr, wdata, exp, cmp)  PI__WREI64("AXI", addr, wdata, exp, cmp)

/* =========================================================================
 * WRITE + READBACK + MASK + RETAIN
 * ========================================================================= */
#define PI_AXI_WRMR8(addr, wdata, mask)   PI__WRMR8("AXI",  addr, wdata, mask)
#define PI_AXI_WRMR16(addr, wdata, mask)  PI__WRMR16("AXI", addr, wdata, mask)
#define PI_AXI_WRMR32(addr, wdata, mask)  PI__WRMR32("AXI", addr, wdata, mask)
#define PI_AXI_WRMR64(addr, wdata, mask)  PI__WRMR64("AXI", addr, wdata, mask)

/* =========================================================================
 * READ-MODIFY-WRITE + READBACK + EXPECT
 * ========================================================================= */
#define PI_AXI_RMWRE8(addr, wdata, mask, exp)   PI__RMWRE8("AXI",  addr, wdata, mask, exp)
#define PI_AXI_RMWRE16(addr, wdata, mask, exp)  PI__RMWRE16("AXI", addr, wdata, mask, exp)
#define PI_AXI_RMWRE32(addr, wdata, mask, exp)  PI__RMWRE32("AXI", addr, wdata, mask, exp)
#define PI_AXI_RMWRE64(addr, wdata, mask, exp)  PI__RMWRE64("AXI", addr, wdata, mask, exp)

/* =========================================================================
 * BITWISE AND
 * ========================================================================= */
#define PI_AXI_BAND8(addr, mask)   PI__BAND8("AXI",  addr, mask)
#define PI_AXI_BAND16(addr, mask)  PI__BAND16("AXI", addr, mask)
#define PI_AXI_BAND32(addr, mask)  PI__BAND32("AXI", addr, mask)
#define PI_AXI_BAND64(addr, mask)  PI__BAND64("AXI", addr, mask)

/* =========================================================================
 * INFINITE POLL
 * ========================================================================= */
#define PI_AXI_POLL8(addr, exp)   PI__POLL8("AXI",  addr, exp)
#define PI_AXI_POLL16(addr, exp)  PI__POLL16("AXI", addr, exp)
#define PI_AXI_POLL32(addr, exp)  PI__POLL32("AXI", addr, exp)
#define PI_AXI_POLL64(addr, exp)  PI__POLL64("AXI", addr, exp)
#define PI_AXI_POLLI8(addr, exp, cmp)   PI__POLLI8("AXI",  addr, exp, cmp)
#define PI_AXI_POLLI16(addr, exp, cmp)  PI__POLLI16("AXI", addr, exp, cmp)
#define PI_AXI_POLLI32(addr, exp, cmp)  PI__POLLI32("AXI", addr, exp, cmp)
#define PI_AXI_POLLI64(addr, exp, cmp)  PI__POLLI64("AXI", addr, exp, cmp)

#endif /* PI_AXI_H */
