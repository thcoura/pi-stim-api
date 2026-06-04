/* SPDX-License-Identifier: Apache-2.0 */
/* Copyright 2026 thcoura */
/*
 * pi_axi4s.h — AXI4-Stream register-access macros
 * The "PI" prefix stands for "Programmable Interface".
 *
 * AXI4-Stream is a unidirectional streaming bus; there is no address phase.
 * The "address" argument in these macros refers to a software-visible
 * status or control register that reflects the stream state (e.g., a
 * FIFO status register that is accessible over a separate APB/AXI4 bus
 * but whose contents are driven by the stream logic).
 *
 * Protocol checks enforced on the SV side:
 *   - TVALID must not deassert once asserted without TREADY acknowledging
 *   - TDATA must be stable while TVALID is high and TREADY is low
 *   - TLAST must mark the final beat of a packet
 *   - TKEEP/TSTRB byte qualifier rules
 *   - X-propagation on TVALID, TDATA, TLAST, TKEEP
 */

#ifndef PI_AXI4S_H
#define PI_AXI4S_H

#include "pi_reg_core.h"

#define PI_AXI4S_R8(addr, dv)    PI__R8("AXI4S",  addr, dv)
#define PI_AXI4S_R16(addr, dv)   PI__R16("AXI4S", addr, dv)
#define PI_AXI4S_R32(addr, dv)   PI__R32("AXI4S", addr, dv)
#define PI_AXI4S_R64(addr, dv)   PI__R64("AXI4S", addr, dv)

#define PI_AXI4S_RE8(addr, e)    PI__RE8("AXI4S",  addr, e)
#define PI_AXI4S_RE16(addr, e)   PI__RE16("AXI4S", addr, e)
#define PI_AXI4S_RE32(addr, e)   PI__RE32("AXI4S", addr, e)
#define PI_AXI4S_RE64(addr, e)   PI__RE64("AXI4S", addr, e)

#define PI_AXI4S_REM8(addr, e, m)    PI__REM8("AXI4S",  addr, e, m)
#define PI_AXI4S_REM16(addr, e, m)   PI__REM16("AXI4S", addr, e, m)
#define PI_AXI4S_REM32(addr, e, m)   PI__REM32("AXI4S", addr, e, m)
#define PI_AXI4S_REM64(addr, e, m)   PI__REM64("AXI4S", addr, e, m)

#define PI_AXI4S_RRE8(addr, dv, e)   PI__RRE8("AXI4S",  addr, dv, e)
#define PI_AXI4S_RRE16(addr, dv, e)  PI__RRE16("AXI4S", addr, dv, e)
#define PI_AXI4S_RRE32(addr, dv, e)  PI__RRE32("AXI4S", addr, dv, e)
#define PI_AXI4S_RRE64(addr, dv, e)  PI__RRE64("AXI4S", addr, dv, e)

#define PI_AXI4S_RREM8(addr, dv, e, m)   PI__RREM8("AXI4S",  addr, dv, e, m)
#define PI_AXI4S_RREM16(addr, dv, e, m)  PI__RREM16("AXI4S", addr, dv, e, m)
#define PI_AXI4S_RREM32(addr, dv, e, m)  PI__RREM32("AXI4S", addr, dv, e, m)
#define PI_AXI4S_RREM64(addr, dv, e, m)  PI__RREM64("AXI4S", addr, dv, e, m)

#define PI_AXI4S_RELU8(addr, lo, hi)   PI__RELU8("AXI4S",  addr, lo, hi)
#define PI_AXI4S_RELU16(addr, lo, hi)  PI__RELU16("AXI4S", addr, lo, hi)
#define PI_AXI4S_RELU32(addr, lo, hi)  PI__RELU32("AXI4S", addr, lo, hi)
#define PI_AXI4S_RELU64(addr, lo, hi)  PI__RELU64("AXI4S", addr, lo, hi)

#define PI_AXI4S_RELS8(addr, lo, hi)   PI__RELS8("AXI4S",  addr, lo, hi)
#define PI_AXI4S_RELS16(addr, lo, hi)  PI__RELS16("AXI4S", addr, lo, hi)
#define PI_AXI4S_RELS32(addr, lo, hi)  PI__RELS32("AXI4S", addr, lo, hi)
#define PI_AXI4S_RELS64(addr, lo, hi)  PI__RELS64("AXI4S", addr, lo, hi)

#define PI_AXI4S_W8(addr, w)    PI__W8("AXI4S",  addr, w)
#define PI_AXI4S_W16(addr, w)   PI__W16("AXI4S", addr, w)
#define PI_AXI4S_W32(addr, w)   PI__W32("AXI4S", addr, w)
#define PI_AXI4S_W64(addr, w)   PI__W64("AXI4S", addr, w)

#define PI_AXI4S_WR8(addr, w)    PI__WR8("AXI4S",  addr, w)
#define PI_AXI4S_WR16(addr, w)   PI__WR16("AXI4S", addr, w)
#define PI_AXI4S_WR32(addr, w)   PI__WR32("AXI4S", addr, w)
#define PI_AXI4S_WR64(addr, w)   PI__WR64("AXI4S", addr, w)

#define PI_AXI4S_WRM8(addr, w, m)    PI__WRM8("AXI4S",  addr, w, m)
#define PI_AXI4S_WRM16(addr, w, m)   PI__WRM16("AXI4S", addr, w, m)
#define PI_AXI4S_WRM32(addr, w, m)   PI__WRM32("AXI4S", addr, w, m)
#define PI_AXI4S_WRM64(addr, w, m)   PI__WRM64("AXI4S", addr, w, m)

#define PI_AXI4S_WRE8(addr, w, e)    PI__WRE8("AXI4S",  addr, w, e)
#define PI_AXI4S_WRE16(addr, w, e)   PI__WRE16("AXI4S", addr, w, e)
#define PI_AXI4S_WRE32(addr, w, e)   PI__WRE32("AXI4S", addr, w, e)
#define PI_AXI4S_WRE64(addr, w, e)   PI__WRE64("AXI4S", addr, w, e)

#define PI_AXI4S_WREM8(addr, w, e, m)    PI__WREM8("AXI4S",  addr, w, e, m)
#define PI_AXI4S_WREM16(addr, w, e, m)   PI__WREM16("AXI4S", addr, w, e, m)
#define PI_AXI4S_WREM32(addr, w, e, m)   PI__WREM32("AXI4S", addr, w, e, m)
#define PI_AXI4S_WREM64(addr, w, e, m)   PI__WREM64("AXI4S", addr, w, e, m)

#define PI_AXI4S_RMW8(addr, w, m)    PI__RMW8("AXI4S",  addr, w, m)
#define PI_AXI4S_RMW16(addr, w, m)   PI__RMW16("AXI4S", addr, w, m)
#define PI_AXI4S_RMW32(addr, w, m)   PI__RMW32("AXI4S", addr, w, m)
#define PI_AXI4S_RMW64(addr, w, m)   PI__RMW64("AXI4S", addr, w, m)

#define PI_AXI4S_RMWR8(addr, w, m)    PI__RMWR8("AXI4S",  addr, w, m)
#define PI_AXI4S_RMWR16(addr, w, m)   PI__RMWR16("AXI4S", addr, w, m)
#define PI_AXI4S_RMWR32(addr, w, m)   PI__RMWR32("AXI4S", addr, w, m)
#define PI_AXI4S_RMWR64(addr, w, m)   PI__RMWR64("AXI4S", addr, w, m)

#define PI_AXI4S_WAIT_RE8(addr, e, n)    PI__WAIT_RE8("AXI4S",  addr, e, n)
#define PI_AXI4S_WAIT_RE16(addr, e, n)   PI__WAIT_RE16("AXI4S", addr, e, n)
#define PI_AXI4S_WAIT_RE32(addr, e, n)   PI__WAIT_RE32("AXI4S", addr, e, n)
#define PI_AXI4S_WAIT_RE64(addr, e, n)   PI__WAIT_RE64("AXI4S", addr, e, n)

#define PI_AXI4S_WAIT_REM8(addr, e, m, n)    PI__WAIT_REM8("AXI4S",  addr, e, m, n)
#define PI_AXI4S_WAIT_REM16(addr, e, m, n)   PI__WAIT_REM16("AXI4S", addr, e, m, n)
#define PI_AXI4S_WAIT_REM32(addr, e, m, n)   PI__WAIT_REM32("AXI4S", addr, e, m, n)
#define PI_AXI4S_WAIT_REM64(addr, e, m, n)   PI__WAIT_REM64("AXI4S", addr, e, m, n)

#define PI_AXI4S_BSET8(addr, m)   PI__BSET8("AXI4S",  addr, m)
#define PI_AXI4S_BSET16(addr, m)  PI__BSET16("AXI4S", addr, m)
#define PI_AXI4S_BSET32(addr, m)  PI__BSET32("AXI4S", addr, m)
#define PI_AXI4S_BSET64(addr, m)  PI__BSET64("AXI4S", addr, m)

#define PI_AXI4S_BCLR8(addr, m)   PI__BCLR8("AXI4S",  addr, m)
#define PI_AXI4S_BCLR16(addr, m)  PI__BCLR16("AXI4S", addr, m)
#define PI_AXI4S_BCLR32(addr, m)  PI__BCLR32("AXI4S", addr, m)
#define PI_AXI4S_BCLR64(addr, m)  PI__BCLR64("AXI4S", addr, m)

#define PI_AXI4S_BINV8(addr, m)   PI__BINV8("AXI4S",  addr, m)
#define PI_AXI4S_BINV16(addr, m)  PI__BINV16("AXI4S", addr, m)
#define PI_AXI4S_BINV32(addr, m)  PI__BINV32("AXI4S", addr, m)
#define PI_AXI4S_BINV64(addr, m)  PI__BINV64("AXI4S", addr, m)

#define PI_AXI4S_RERR8(addr)   PI__RERR8("AXI4S",  addr)
#define PI_AXI4S_RERR16(addr)  PI__RERR16("AXI4S", addr)
#define PI_AXI4S_RERR32(addr)  PI__RERR32("AXI4S", addr)
#define PI_AXI4S_RERR64(addr)  PI__RERR64("AXI4S", addr)

#define PI_AXI4S_WERR8(addr, w)   PI__WERR8("AXI4S",  addr, w)
#define PI_AXI4S_WERR16(addr, w)  PI__WERR16("AXI4S", addr, w)
#define PI_AXI4S_WERR32(addr, w)  PI__WERR32("AXI4S", addr, w)
#define PI_AXI4S_WERR64(addr, w)  PI__WERR64("AXI4S", addr, w)

/* =========================================================================
 * WRITE AND CHECK — PI_AXI4S_WCK<N> / PI_AXI4S_WCKM<N>
 * AXI4-Stream note: the "address" here refers to a software-visible
 * status/control register reachable via a separate configuration bus (e.g.,
 * an APB or AXI4-Lite register interface that controls the streaming IP).
 * The write integrity check verifies that configuration registers for the
 * stream were correctly set — not the stream data itself, which is not
 * memory-mapped in the conventional sense.
 * ========================================================================= */
#define PI_AXI4S_WCK8(addr, w)    PI__WCK8("AXI4S",  addr, w)
#define PI_AXI4S_WCK16(addr, w)   PI__WCK16("AXI4S", addr, w)
#define PI_AXI4S_WCK32(addr, w)   PI__WCK32("AXI4S", addr, w)
#define PI_AXI4S_WCK64(addr, w)   PI__WCK64("AXI4S", addr, w)

#define PI_AXI4S_WCKM8(addr, w, m)    PI__WCKM8("AXI4S",  addr, w, m)
#define PI_AXI4S_WCKM16(addr, w, m)   PI__WCKM16("AXI4S", addr, w, m)
#define PI_AXI4S_WCKM32(addr, w, m)   PI__WCKM32("AXI4S", addr, w, m)
#define PI_AXI4S_WCKM64(addr, w, m)   PI__WCKM64("AXI4S", addr, w, m)

#define PI_AXI4S_REI8(addr, e, c)    PI__REI8("AXI4S",  addr, e, c)
#define PI_AXI4S_REI16(addr, e, c)   PI__REI16("AXI4S", addr, e, c)
#define PI_AXI4S_REI32(addr, e, c)   PI__REI32("AXI4S", addr, e, c)
#define PI_AXI4S_REI64(addr, e, c)   PI__REI64("AXI4S", addr, e, c)

#define PI_AXI4S_WRI8(addr, w, c)    PI__WRI8("AXI4S",  addr, w, c)
#define PI_AXI4S_WRI16(addr, w, c)   PI__WRI16("AXI4S", addr, w, c)
#define PI_AXI4S_WRI32(addr, w, c)   PI__WRI32("AXI4S", addr, w, c)
#define PI_AXI4S_WRI64(addr, w, c)   PI__WRI64("AXI4S", addr, w, c)

#define PI_AXI4S_WREI8(addr, w, e, c)    PI__WREI8("AXI4S",  addr, w, e, c)
#define PI_AXI4S_WREI16(addr, w, e, c)   PI__WREI16("AXI4S", addr, w, e, c)
#define PI_AXI4S_WREI32(addr, w, e, c)   PI__WREI32("AXI4S", addr, w, e, c)
#define PI_AXI4S_WREI64(addr, w, e, c)   PI__WREI64("AXI4S", addr, w, e, c)

#define PI_AXI4S_WRMR8(addr, w, m)    PI__WRMR8("AXI4S",  addr, w, m)
#define PI_AXI4S_WRMR16(addr, w, m)   PI__WRMR16("AXI4S", addr, w, m)
#define PI_AXI4S_WRMR32(addr, w, m)   PI__WRMR32("AXI4S", addr, w, m)
#define PI_AXI4S_WRMR64(addr, w, m)   PI__WRMR64("AXI4S", addr, w, m)

#define PI_AXI4S_RMWRE8(addr, w, m, e)    PI__RMWRE8("AXI4S",  addr, w, m, e)
#define PI_AXI4S_RMWRE16(addr, w, m, e)   PI__RMWRE16("AXI4S", addr, w, m, e)
#define PI_AXI4S_RMWRE32(addr, w, m, e)   PI__RMWRE32("AXI4S", addr, w, m, e)
#define PI_AXI4S_RMWRE64(addr, w, m, e)   PI__RMWRE64("AXI4S", addr, w, m, e)

#define PI_AXI4S_BAND8(addr, m)    PI__BAND8("AXI4S",  addr, m)
#define PI_AXI4S_BAND16(addr, m)   PI__BAND16("AXI4S", addr, m)
#define PI_AXI4S_BAND32(addr, m)   PI__BAND32("AXI4S", addr, m)
#define PI_AXI4S_BAND64(addr, m)   PI__BAND64("AXI4S", addr, m)

#define PI_AXI4S_POLL8(addr, e)    PI__POLL8("AXI4S",  addr, e)
#define PI_AXI4S_POLL16(addr, e)   PI__POLL16("AXI4S", addr, e)
#define PI_AXI4S_POLL32(addr, e)   PI__POLL32("AXI4S", addr, e)
#define PI_AXI4S_POLL64(addr, e)   PI__POLL64("AXI4S", addr, e)

#define PI_AXI4S_POLLI8(addr, e, m)    PI__POLLI8("AXI4S",  addr, e, m)
#define PI_AXI4S_POLLI16(addr, e, m)   PI__POLLI16("AXI4S", addr, e, m)
#define PI_AXI4S_POLLI32(addr, e, m)   PI__POLLI32("AXI4S", addr, e, m)
#define PI_AXI4S_POLLI64(addr, e, m)   PI__POLLI64("AXI4S", addr, e, m)

#endif /* PI_AXI4S_H */
