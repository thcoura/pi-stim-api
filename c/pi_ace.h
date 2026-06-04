/* SPDX-License-Identifier: Apache-2.0 */
/* Copyright 2026 thcoura */
/*
 * pi_ace.h — ACE register-access macros (cache-coherency extensions)
 *
 * ACE adds a coherent snoop channel (AC) and cache-maintenance operations
 * on top of the full AXI4 channel set.  Error responses use the same
 * BRESP / RRESP encoding as AXI4.  The SV checker additionally verifies:
 *   - ACVALID / ACREADY handshake
 *   - Snoop address (ACADDR) and snoop type (ACSNOOP) encoding
 *   - CRRESP coherent response validity
 *   - CDVALID / CDREADY data transfer on snoop with data
 *   - Cache state consistency (DVM messages)
 *
 * The "PI" prefix stands for "Programmable Interface".
 */

#ifndef PI_ACE_H
#define PI_ACE_H

#include "pi_reg_core.h"

#define PI_ACE_R8(addr, dv)    PI__R8("ACE",  addr, dv)
#define PI_ACE_R16(addr, dv)   PI__R16("ACE", addr, dv)
#define PI_ACE_R32(addr, dv)   PI__R32("ACE", addr, dv)
#define PI_ACE_R64(addr, dv)   PI__R64("ACE", addr, dv)

#define PI_ACE_RE8(addr, e)    PI__RE8("ACE",  addr, e)
#define PI_ACE_RE16(addr, e)   PI__RE16("ACE", addr, e)
#define PI_ACE_RE32(addr, e)   PI__RE32("ACE", addr, e)
#define PI_ACE_RE64(addr, e)   PI__RE64("ACE", addr, e)

#define PI_ACE_REM8(addr, e, m)    PI__REM8("ACE",  addr, e, m)
#define PI_ACE_REM16(addr, e, m)   PI__REM16("ACE", addr, e, m)
#define PI_ACE_REM32(addr, e, m)   PI__REM32("ACE", addr, e, m)
#define PI_ACE_REM64(addr, e, m)   PI__REM64("ACE", addr, e, m)

#define PI_ACE_RRE8(addr, dv, e)   PI__RRE8("ACE",  addr, dv, e)
#define PI_ACE_RRE16(addr, dv, e)  PI__RRE16("ACE", addr, dv, e)
#define PI_ACE_RRE32(addr, dv, e)  PI__RRE32("ACE", addr, dv, e)
#define PI_ACE_RRE64(addr, dv, e)  PI__RRE64("ACE", addr, dv, e)

#define PI_ACE_RREM8(addr, dv, e, m)   PI__RREM8("ACE",  addr, dv, e, m)
#define PI_ACE_RREM16(addr, dv, e, m)  PI__RREM16("ACE", addr, dv, e, m)
#define PI_ACE_RREM32(addr, dv, e, m)  PI__RREM32("ACE", addr, dv, e, m)
#define PI_ACE_RREM64(addr, dv, e, m)  PI__RREM64("ACE", addr, dv, e, m)

#define PI_ACE_RELU8(addr, lo, hi)   PI__RELU8("ACE",  addr, lo, hi)
#define PI_ACE_RELU16(addr, lo, hi)  PI__RELU16("ACE", addr, lo, hi)
#define PI_ACE_RELU32(addr, lo, hi)  PI__RELU32("ACE", addr, lo, hi)
#define PI_ACE_RELU64(addr, lo, hi)  PI__RELU64("ACE", addr, lo, hi)

#define PI_ACE_RELS8(addr, lo, hi)   PI__RELS8("ACE",  addr, lo, hi)
#define PI_ACE_RELS16(addr, lo, hi)  PI__RELS16("ACE", addr, lo, hi)
#define PI_ACE_RELS32(addr, lo, hi)  PI__RELS32("ACE", addr, lo, hi)
#define PI_ACE_RELS64(addr, lo, hi)  PI__RELS64("ACE", addr, lo, hi)

#define PI_ACE_W8(addr, w)    PI__W8("ACE",  addr, w)
#define PI_ACE_W16(addr, w)   PI__W16("ACE", addr, w)
#define PI_ACE_W32(addr, w)   PI__W32("ACE", addr, w)
#define PI_ACE_W64(addr, w)   PI__W64("ACE", addr, w)

#define PI_ACE_WR8(addr, w)    PI__WR8("ACE",  addr, w)
#define PI_ACE_WR16(addr, w)   PI__WR16("ACE", addr, w)
#define PI_ACE_WR32(addr, w)   PI__WR32("ACE", addr, w)
#define PI_ACE_WR64(addr, w)   PI__WR64("ACE", addr, w)

#define PI_ACE_WRM8(addr, w, m)    PI__WRM8("ACE",  addr, w, m)
#define PI_ACE_WRM16(addr, w, m)   PI__WRM16("ACE", addr, w, m)
#define PI_ACE_WRM32(addr, w, m)   PI__WRM32("ACE", addr, w, m)
#define PI_ACE_WRM64(addr, w, m)   PI__WRM64("ACE", addr, w, m)

#define PI_ACE_WRE8(addr, w, e)    PI__WRE8("ACE",  addr, w, e)
#define PI_ACE_WRE16(addr, w, e)   PI__WRE16("ACE", addr, w, e)
#define PI_ACE_WRE32(addr, w, e)   PI__WRE32("ACE", addr, w, e)
#define PI_ACE_WRE64(addr, w, e)   PI__WRE64("ACE", addr, w, e)

#define PI_ACE_WREM8(addr, w, e, m)    PI__WREM8("ACE",  addr, w, e, m)
#define PI_ACE_WREM16(addr, w, e, m)   PI__WREM16("ACE", addr, w, e, m)
#define PI_ACE_WREM32(addr, w, e, m)   PI__WREM32("ACE", addr, w, e, m)
#define PI_ACE_WREM64(addr, w, e, m)   PI__WREM64("ACE", addr, w, e, m)

#define PI_ACE_RMW8(addr, w, m)    PI__RMW8("ACE",  addr, w, m)
#define PI_ACE_RMW16(addr, w, m)   PI__RMW16("ACE", addr, w, m)
#define PI_ACE_RMW32(addr, w, m)   PI__RMW32("ACE", addr, w, m)
#define PI_ACE_RMW64(addr, w, m)   PI__RMW64("ACE", addr, w, m)

#define PI_ACE_RMWR8(addr, w, m)    PI__RMWR8("ACE",  addr, w, m)
#define PI_ACE_RMWR16(addr, w, m)   PI__RMWR16("ACE", addr, w, m)
#define PI_ACE_RMWR32(addr, w, m)   PI__RMWR32("ACE", addr, w, m)
#define PI_ACE_RMWR64(addr, w, m)   PI__RMWR64("ACE", addr, w, m)

#define PI_ACE_WAIT_RE8(addr, e, n)    PI__WAIT_RE8("ACE",  addr, e, n)
#define PI_ACE_WAIT_RE16(addr, e, n)   PI__WAIT_RE16("ACE", addr, e, n)
#define PI_ACE_WAIT_RE32(addr, e, n)   PI__WAIT_RE32("ACE", addr, e, n)
#define PI_ACE_WAIT_RE64(addr, e, n)   PI__WAIT_RE64("ACE", addr, e, n)

#define PI_ACE_WAIT_REM8(addr, e, m, n)    PI__WAIT_REM8("ACE",  addr, e, m, n)
#define PI_ACE_WAIT_REM16(addr, e, m, n)   PI__WAIT_REM16("ACE", addr, e, m, n)
#define PI_ACE_WAIT_REM32(addr, e, m, n)   PI__WAIT_REM32("ACE", addr, e, m, n)
#define PI_ACE_WAIT_REM64(addr, e, m, n)   PI__WAIT_REM64("ACE", addr, e, m, n)

#define PI_ACE_BSET8(addr, m)   PI__BSET8("ACE",  addr, m)
#define PI_ACE_BSET16(addr, m)  PI__BSET16("ACE", addr, m)
#define PI_ACE_BSET32(addr, m)  PI__BSET32("ACE", addr, m)
#define PI_ACE_BSET64(addr, m)  PI__BSET64("ACE", addr, m)

#define PI_ACE_BCLR8(addr, m)   PI__BCLR8("ACE",  addr, m)
#define PI_ACE_BCLR16(addr, m)  PI__BCLR16("ACE", addr, m)
#define PI_ACE_BCLR32(addr, m)  PI__BCLR32("ACE", addr, m)
#define PI_ACE_BCLR64(addr, m)  PI__BCLR64("ACE", addr, m)

#define PI_ACE_BINV8(addr, m)   PI__BINV8("ACE",  addr, m)
#define PI_ACE_BINV16(addr, m)  PI__BINV16("ACE", addr, m)
#define PI_ACE_BINV32(addr, m)  PI__BINV32("ACE", addr, m)
#define PI_ACE_BINV64(addr, m)  PI__BINV64("ACE", addr, m)

#define PI_ACE_RERR8(addr)   PI__RERR8("ACE",  addr)
#define PI_ACE_RERR16(addr)  PI__RERR16("ACE", addr)
#define PI_ACE_RERR32(addr)  PI__RERR32("ACE", addr)
#define PI_ACE_RERR64(addr)  PI__RERR64("ACE", addr)

#define PI_ACE_WERR8(addr, w)   PI__WERR8("ACE",  addr, w)
#define PI_ACE_WERR16(addr, w)  PI__WERR16("ACE", addr, w)
#define PI_ACE_WERR32(addr, w)  PI__WERR32("ACE", addr, w)
#define PI_ACE_WERR64(addr, w)  PI__WERR64("ACE", addr, w)

/* =========================================================================
 * WRITE AND CHECK — PI_ACE_WCK<N> / PI_ACE_WCKM<N>
 * ACE note: on a coherent interconnect a write followed by a read to the
 * same address may be served from a local cache rather than the register.
 * If the target address is a device-type (non-cacheable) memory region, the
 * cache is bypassed and the read reaches the register directly — this is the
 * intended usage.  Ensure AWCACHE/ARCACHE are set to device-type (4'b0000)
 * for register accesses through an ACE port.
 * ========================================================================= */
#define PI_ACE_WCK8(addr, w)    PI__WCK8("ACE",  addr, w)
#define PI_ACE_WCK16(addr, w)   PI__WCK16("ACE", addr, w)
#define PI_ACE_WCK32(addr, w)   PI__WCK32("ACE", addr, w)
#define PI_ACE_WCK64(addr, w)   PI__WCK64("ACE", addr, w)

#define PI_ACE_WCKM8(addr, w, m)    PI__WCKM8("ACE",  addr, w, m)
#define PI_ACE_WCKM16(addr, w, m)   PI__WCKM16("ACE", addr, w, m)
#define PI_ACE_WCKM32(addr, w, m)   PI__WCKM32("ACE", addr, w, m)
#define PI_ACE_WCKM64(addr, w, m)   PI__WCKM64("ACE", addr, w, m)

/* =========================================================================
 * READ + EXPECT + IGNORE — PI_ACE_REI<N>
 * Naming alias.
 * ========================================================================= */
#define PI_ACE_REI8(addr, exp, cmp)   PI__REI8("ACE",  addr, exp, cmp)
#define PI_ACE_REI16(addr, exp, cmp)  PI__REI16("ACE", addr, exp, cmp)
#define PI_ACE_REI32(addr, exp, cmp)  PI__REI32("ACE", addr, exp, cmp)
#define PI_ACE_REI64(addr, exp, cmp)  PI__REI64("ACE", addr, exp, cmp)

/* =========================================================================
 * WRITE + READBACK + IGNORE — PI_ACE_WRI<N>
 * Naming alias.
 * ========================================================================= */
#define PI_ACE_WRI8(addr, wdata, cmp)   PI__WRI8("ACE",  addr, wdata, cmp)
#define PI_ACE_WRI16(addr, wdata, cmp)  PI__WRI16("ACE", addr, wdata, cmp)
#define PI_ACE_WRI32(addr, wdata, cmp)  PI__WRI32("ACE", addr, wdata, cmp)
#define PI_ACE_WRI64(addr, wdata, cmp)  PI__WRI64("ACE", addr, wdata, cmp)

/* =========================================================================
 * WRITE + READBACK + EXPECT + IGNORE — PI_ACE_WREI<N>
 * Naming alias.
 * ========================================================================= */
#define PI_ACE_WREI8(addr, wdata, exp, cmp)   PI__WREI8("ACE",  addr, wdata, exp, cmp)
#define PI_ACE_WREI16(addr, wdata, exp, cmp)  PI__WREI16("ACE", addr, wdata, exp, cmp)
#define PI_ACE_WREI32(addr, wdata, exp, cmp)  PI__WREI32("ACE", addr, wdata, exp, cmp)
#define PI_ACE_WREI64(addr, wdata, exp, cmp)  PI__WREI64("ACE", addr, wdata, exp, cmp)

/* =========================================================================
 * WRITE + READBACK + MASK + RETAIN — PI_ACE_WRMR<N>
 * Stricter WRM: checks non-writable bits retained original value.
 * ========================================================================= */
#define PI_ACE_WRMR8(addr, wdata, mask)   PI__WRMR8("ACE",  addr, wdata, mask)
#define PI_ACE_WRMR16(addr, wdata, mask)  PI__WRMR16("ACE", addr, wdata, mask)
#define PI_ACE_WRMR32(addr, wdata, mask)  PI__WRMR32("ACE", addr, wdata, mask)
#define PI_ACE_WRMR64(addr, wdata, mask)  PI__WRMR64("ACE", addr, wdata, mask)

/* =========================================================================
 * READ-MODIFY-WRITE + READBACK + EXPECT — PI_ACE_RMWRE<N>
 * ========================================================================= */
#define PI_ACE_RMWRE8(addr, wdata, mask, exp)   PI__RMWRE8("ACE",  addr, wdata, mask, exp)
#define PI_ACE_RMWRE16(addr, wdata, mask, exp)  PI__RMWRE16("ACE", addr, wdata, mask, exp)
#define PI_ACE_RMWRE32(addr, wdata, mask, exp)  PI__RMWRE32("ACE", addr, wdata, mask, exp)
#define PI_ACE_RMWRE64(addr, wdata, mask, exp)  PI__RMWRE64("ACE", addr, wdata, mask, exp)

/* =========================================================================
 * BITWISE AND — PI_ACE_BAND<N>
 * ========================================================================= */
#define PI_ACE_BAND8(addr, mask)   PI__BAND8("ACE",  addr, mask)
#define PI_ACE_BAND16(addr, mask)  PI__BAND16("ACE", addr, mask)
#define PI_ACE_BAND32(addr, mask)  PI__BAND32("ACE", addr, mask)
#define PI_ACE_BAND64(addr, mask)  PI__BAND64("ACE", addr, mask)

/* =========================================================================
 * INFINITE POLL — PI_ACE_POLL<N>
 * ========================================================================= */
#define PI_ACE_POLL8(addr, exp)   PI__POLL8("ACE",  addr, exp)
#define PI_ACE_POLL16(addr, exp)  PI__POLL16("ACE", addr, exp)
#define PI_ACE_POLL32(addr, exp)  PI__POLL32("ACE", addr, exp)
#define PI_ACE_POLL64(addr, exp)  PI__POLL64("ACE", addr, exp)

/* =========================================================================
 * INFINITE POLL + IGNORE — PI_ACE_POLLI<N>
 * ========================================================================= */
#define PI_ACE_POLLI8(addr, exp, cmp)   PI__POLLI8("ACE",  addr, exp, cmp)
#define PI_ACE_POLLI16(addr, exp, cmp)  PI__POLLI16("ACE", addr, exp, cmp)
#define PI_ACE_POLLI32(addr, exp, cmp)  PI__POLLI32("ACE", addr, exp, cmp)
#define PI_ACE_POLLI64(addr, exp, cmp)  PI__POLLI64("ACE", addr, exp, cmp)

#endif /* PI_ACE_H */
