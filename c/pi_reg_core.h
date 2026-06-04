/* SPDX-License-Identifier: Apache-2.0 */
/* Copyright 2026 thcoura */
/*
 * pi_reg_core.h — Core register-access implementation (internal, NOT user-facing)
 *
 * Every operation is a plain volatile read or write to a memory-mapped
 * address.  There is no DPI-C, no simulator API, and no PI_SIM_MODE guard.
 * The same compiled binary works under VCS, Questa, Xcelium, and on
 * bare-metal / emulation targets.
 *
 * SV-side visibility
 *  All bus transactions produced by these macros are observed by the
 *  protocol checkers (pi_*_checker.sv) and WCK monitors (pi_wck_mon_*.sv)
 *  which watch the physical bus wires in RTL.  No communication from C to
 *  SV is needed for monitoring — the bus protocol itself carries all
 *  necessary information.
 *
 * WCK / WCKM
 *  The write-and-check macros issue one write bus transaction followed by
 *  one read bus transaction.  The C code discards the read value.  The SV
 *  WCK monitor captures the data bus wire on the read phase, calls
 *  $isunknown(), and performs the masked comparison in SystemVerilog where
 *  X/Z logic states are visible.  If a failure is detected the monitor
 *  calls $error (simulator log) and increments the SV_ERR_COUNT register in
 *  the communication slave.  C reads SV_ERR_COUNT at shutdown.
 */

#ifndef PI_REG_CORE_H
#define PI_REG_CORE_H

#include "pi_types.h"
#include "pi_util_internal.h"
#include <stdio.h>
#include <inttypes.h>

/* =========================================================================
 * Internal error printers
 * ========================================================================= */

/* Read mismatch */
static inline void pi__err_mismatch(
        const char* bus, const char* op,
        const char* file, int line, const char* func,
        uint64_t address, uint64_t actual, uint64_t expected,
        uint64_t mask, int width_bits,
        int has_write, uint64_t write_data) {

    pi__header_line(op, bus,
        "Read data does NOT match expected value — COMPARISON FAILED");
    pi__location_block(file, line, func);
    pi__print_sub();
    pi__data_block(bus, address, has_write, write_data,
                   1, expected, actual, mask, width_bits);
    pi__print_sub();
    fprintf(stderr,
        "  POSSIBLE CAUSES:\n"
        "  (a) Register was not written correctly before this read.\n"
        "      Use PI_%s_WCK%d (SV-side check) to detect X/Z on the bus.\n"
        "  (b) Register has read-clear, auto-clear, or W1C behaviour.\n"
        "  (c) Another master modified the register between write and read.\n"
        "  (d) DUT functional defect in the register implementation.\n"
        "  (e) Address 0x%0*" PRIX64 " decoded to the wrong slave.\n"
        "  (f) Bus protocol violation corrupted the data phase —\n"
        "      check the SV protocol checker output for this bus.\n",
        bus, width_bits, width_bits/4, address);
    pi__footer();
}

/* Range error */
static inline void pi__err_range(
        const char* bus, const char* op,
        const char* file, int line, const char* func,
        uint64_t address, int64_t actual, int64_t lo, int64_t hi,
        int is_signed, int width_bits) {

    pi__header_line(op, bus, "Read data is OUTSIDE the expected range");
    pi__location_block(file, line, func);
    pi__print_sub();
    fprintf(stderr,
        "  Bus Protocol : %s\n"
        "  Bus Address  : 0x%0*" PRIX64 "\n"
        "  Expected Low : %" PRId64 "\n"
        "  Expected High: %" PRId64 "\n"
        "  Actual Value : %" PRId64 "\n"
        "  Comparison   : %s\n",
        pi__bus_full_name(bus),
        width_bits/4, address, lo, hi, actual,
        is_signed ? "Signed" : "Unsigned");
    pi__print_sub();
    fprintf(stderr,
        "  POSSIBLE CAUSES:\n"
        "  (a) Hardware not yet in expected state — use WAIT_RE%d to poll.\n"
        "  (b) DUT functional bug causing out-of-range value.\n"
        "  (c) Expected range [%" PRId64 ",%" PRId64 "] incorrect.\n",
        width_bits, lo, hi);
    pi__footer();
}

/* Timeout error */
static inline void pi__err_timeout(
        const char* bus, const char* op,
        const char* file, int line, const char* func,
        uint64_t address, uint64_t last_read, uint64_t expected,
        uint64_t mask, uint16_t attempts, int width_bits) {

    char bits_list[256];
    pi__list_differing_bits(last_read, expected, mask, width_bits, bits_list);
    pi__header_line(op, bus,
        "TIMEOUT — expected data never appeared within the read limit");
    pi__location_block(file, line, func);
    pi__print_sub();
    fprintf(stderr,
        "  Bus Protocol : %s\n"
        "  Bus Address  : 0x%0*" PRIX64 "\n"
        "  Expected     : 0x%0*" PRIX64 "\n"
        "  Last Read    : 0x%0*" PRIX64 "\n"
        "  Compare Mask : 0x%0*" PRIX64 "\n"
        "  Still failing: %s\n"
        "  Max Attempts : %u\n",
        pi__bus_full_name(bus),
        width_bits/4, address,
        width_bits/4, expected,
        width_bits/4, last_read,
        width_bits/4, mask,
        bits_list, (unsigned)attempts);
    pi__print_sub();
    fprintf(stderr,
        "  POSSIBLE CAUSES:\n"
        "  (a) Hardware event that should set the bit has not occurred.\n"
        "  (b) %u attempts insufficient — increase or set to 0 (infinite).\n"
        "  (c) Target clock domain ungated or in reset.\n"
        "  (d) DUT functional bug preventing the bit from being set.\n",
        (unsigned)attempts);
    pi__footer();
}

/* Error-response failure */
static inline void pi__err_errresp(
        const char* bus, const char* op,
        const char* file, int line, const char* func,
        uint64_t address, int is_write, int got_error) {

    pi__header_line(op, bus, got_error
        ? "Unexpected bus ERROR RESPONSE on a normal transfer"
        : "Expected bus ERROR RESPONSE was NOT generated");
    pi__location_block(file, line, func);
    pi__print_sub();
    fprintf(stderr,
        "  Bus Protocol : %s\n"
        "  Bus Address  : 0x%08" PRIX64 "\n"
        "  Transfer     : %s\n",
        pi__bus_full_name(bus), address,
        is_write ? "WRITE" : "READ");
    if (!got_error)
        fprintf(stderr,
            "  Expected bus error response was NOT received.\n"
            "  The slave must signal HRESP=ERROR / PSLVERR=1 / RRESP=SLVERR\n"
            "  for this access.  Check protection/decode logic.\n");
    else
        fprintf(stderr,
            "  An ERROR RESPONSE was received on a transfer that did not\n"
            "  expect one.  Check HPROT/AxPROT attributes and slave mapping.\n");
    pi__footer();
}

/* =========================================================================
 * R — Read, store in variable
 * ========================================================================= */
#define PI__R(bus, bits, vtype, utype, addr, dv) \
    do { \
        (dv) = (utype)(*(volatile vtype*)&(addr)); \
        pi__fail_status = 0; \
    } while(0)

#define PI__R8(b,a,d)   PI__R(b, 8,  vuint8_t,  uint8_t,  a,d)
#define PI__R16(b,a,d)  PI__R(b, 16, vuint16_t, uint16_t, a,d)
#define PI__R32(b,a,d)  PI__R(b, 32, vuint32_t, uint32_t, a,d)
#define PI__R64(b,a,d)  PI__R(b, 64, vuint64_t, uint64_t, a,d)

/* =========================================================================
 * RE — Read + Expect exact match
 * ========================================================================= */
#define PI__RE(bus, bits, vtype, utype, addr, exp) \
    do { \
        const char* pi__f=__FILE__; int pi__l=__LINE__; \
        const char* pi__fn=__func__; \
        utype pi__act = (utype)(*(volatile vtype*)&(addr)); \
        utype pi__exp = (utype)(exp); \
        utype pi__msk = (utype)-1; \
        pi__fail_status = 0; \
        if (pi__act != pi__exp) { \
            pi__err_mismatch(bus,"PI_"bus"_RE"#bits,pi__f,pi__l,pi__fn, \
                (uint64_t)(uintptr_t)&(addr),(uint64_t)pi__act, \
                (uint64_t)pi__exp,(uint64_t)pi__msk,bits,0,0); \
            pi__increment_error(); \
        } \
    } while(0)

#define PI__RE8(b,a,e)   PI__RE(b, 8,  vuint8_t,  uint8_t,  a,e)
#define PI__RE16(b,a,e)  PI__RE(b, 16, vuint16_t, uint16_t, a,e)
#define PI__RE32(b,a,e)  PI__RE(b, 32, vuint32_t, uint32_t, a,e)
#define PI__RE64(b,a,e)  PI__RE(b, 64, vuint64_t, uint64_t, a,e)

/* =========================================================================
 * REM — Read + Expect + Mask
 * ========================================================================= */
#define PI__REM(bus, bits, vtype, utype, addr, exp, msk) \
    do { \
        const char* pi__f=__FILE__; int pi__l=__LINE__; \
        const char* pi__fn=__func__; \
        utype pi__act = (utype)(*(volatile vtype*)&(addr)); \
        utype pi__exp = (utype)(exp); \
        utype pi__msk = (utype)(msk); \
        pi__fail_status = 0; \
        if ((pi__act & pi__msk) != (pi__exp & pi__msk)) { \
            pi__err_mismatch(bus,"PI_"bus"_REM"#bits,pi__f,pi__l,pi__fn, \
                (uint64_t)(uintptr_t)&(addr),(uint64_t)pi__act, \
                (uint64_t)pi__exp,(uint64_t)pi__msk,bits,0,0); \
            pi__increment_error(); \
        } \
    } while(0)

#define PI__REM8(b,a,e,m)   PI__REM(b, 8,  vuint8_t,  uint8_t,  a,e,m)
#define PI__REM16(b,a,e,m)  PI__REM(b, 16, vuint16_t, uint16_t, a,e,m)
#define PI__REM32(b,a,e,m)  PI__REM(b, 32, vuint32_t, uint32_t, a,e,m)
#define PI__REM64(b,a,e,m)  PI__REM(b, 64, vuint64_t, uint64_t, a,e,m)

/* =========================================================================
 * RRE — Read into variable + Expect
 * ========================================================================= */
#define PI__RRE(bus, bits, vtype, utype, addr, dv, exp) \
    do { \
        const char* pi__f=__FILE__; int pi__l=__LINE__; \
        const char* pi__fn=__func__; \
        utype pi__act = (utype)(*(volatile vtype*)&(addr)); \
        utype pi__exp = (utype)(exp); \
        utype pi__msk = (utype)-1; \
        (dv) = pi__act; \
        pi__fail_status = 0; \
        if (pi__act != pi__exp) { \
            pi__err_mismatch(bus,"PI_"bus"_RRE"#bits,pi__f,pi__l,pi__fn, \
                (uint64_t)(uintptr_t)&(addr),(uint64_t)pi__act, \
                (uint64_t)pi__exp,(uint64_t)pi__msk,bits,0,0); \
            pi__increment_error(); \
        } \
    } while(0)

#define PI__RRE8(b,a,d,e)   PI__RRE(b, 8,  vuint8_t,  uint8_t,  a,d,e)
#define PI__RRE16(b,a,d,e)  PI__RRE(b, 16, vuint16_t, uint16_t, a,d,e)
#define PI__RRE32(b,a,d,e)  PI__RRE(b, 32, vuint32_t, uint32_t, a,d,e)
#define PI__RRE64(b,a,d,e)  PI__RRE(b, 64, vuint64_t, uint64_t, a,d,e)

/* =========================================================================
 * RREM — Read into variable + Expect + Mask
 * ========================================================================= */
#define PI__RREM(bus, bits, vtype, utype, addr, dv, exp, msk) \
    do { \
        const char* pi__f=__FILE__; int pi__l=__LINE__; \
        const char* pi__fn=__func__; \
        utype pi__act = (utype)(*(volatile vtype*)&(addr)); \
        utype pi__exp = (utype)(exp); \
        utype pi__msk = (utype)(msk); \
        (dv) = pi__act; \
        pi__fail_status = 0; \
        if ((pi__act & pi__msk) != (pi__exp & pi__msk)) { \
            pi__err_mismatch(bus,"PI_"bus"_RREM"#bits,pi__f,pi__l,pi__fn, \
                (uint64_t)(uintptr_t)&(addr),(uint64_t)pi__act, \
                (uint64_t)pi__exp,(uint64_t)pi__msk,bits,0,0); \
            pi__increment_error(); \
        } \
    } while(0)

#define PI__RREM8(b,a,d,e,m)   PI__RREM(b, 8,  vuint8_t,  uint8_t,  a,d,e,m)
#define PI__RREM16(b,a,d,e,m)  PI__RREM(b, 16, vuint16_t, uint16_t, a,d,e,m)
#define PI__RREM32(b,a,d,e,m)  PI__RREM(b, 32, vuint32_t, uint32_t, a,d,e,m)
#define PI__RREM64(b,a,d,e,m)  PI__RREM(b, 64, vuint64_t, uint64_t, a,d,e,m)

/* =========================================================================
 * RELU — Range check unsigned
 * ========================================================================= */
#define PI__RELU(bus, bits, vtype, utype, addr, lo, hi) \
    do { \
        const char* pi__f=__FILE__; int pi__l=__LINE__; \
        const char* pi__fn=__func__; \
        utype pi__act = (utype)(*(volatile vtype*)&(addr)); \
        utype pi__lo  = (utype)(lo); \
        utype pi__hi  = (utype)(hi); \
        pi__fail_status = 0; \
        if (pi__act < pi__lo || pi__act > pi__hi) { \
            pi__err_range(bus,"PI_"bus"_RELU"#bits,pi__f,pi__l,pi__fn, \
                (uint64_t)(uintptr_t)&(addr),(int64_t)pi__act, \
                (int64_t)pi__lo,(int64_t)pi__hi,0,bits); \
            pi__increment_error(); \
        } \
    } while(0)

#define PI__RELU8(b,a,l,h)   PI__RELU(b, 8,  vuint8_t,  uint8_t,  a,l,h)
#define PI__RELU16(b,a,l,h)  PI__RELU(b, 16, vuint16_t, uint16_t, a,l,h)
#define PI__RELU32(b,a,l,h)  PI__RELU(b, 32, vuint32_t, uint32_t, a,l,h)
#define PI__RELU64(b,a,l,h)  PI__RELU(b, 64, vuint64_t, uint64_t, a,l,h)

/* =========================================================================
 * RELS — Range check signed
 * ========================================================================= */
#define PI__RELS(bus, bits, vtype, itype, addr, lo, hi) \
    do { \
        const char* pi__f=__FILE__; int pi__l=__LINE__; \
        const char* pi__fn=__func__; \
        itype pi__act = (itype)(*(volatile vtype*)&(addr)); \
        itype pi__lo  = (itype)(lo); \
        itype pi__hi  = (itype)(hi); \
        pi__fail_status = 0; \
        if (pi__act < pi__lo || pi__act > pi__hi) { \
            pi__err_range(bus,"PI_"bus"_RELS"#bits,pi__f,pi__l,pi__fn, \
                (uint64_t)(uintptr_t)&(addr),(int64_t)pi__act, \
                (int64_t)pi__lo,(int64_t)pi__hi,1,bits); \
            pi__increment_error(); \
        } \
    } while(0)

#define PI__RELS8(b,a,l,h)   PI__RELS(b, 8,  vint8_t,  int8_t,  a,l,h)
#define PI__RELS16(b,a,l,h)  PI__RELS(b, 16, vint16_t, int16_t, a,l,h)
#define PI__RELS32(b,a,l,h)  PI__RELS(b, 32, vint32_t, int32_t, a,l,h)
#define PI__RELS64(b,a,l,h)  PI__RELS(b, 64, vint64_t, int64_t, a,l,h)

/* =========================================================================
 * W — Write
 * ========================================================================= */
#define PI__W(bus, bits, vtype, utype, addr, wd) \
    do { \
        *(volatile vtype*)&(addr) = (vtype)(utype)(wd); \
        pi__fail_status = 0; \
    } while(0)

#define PI__W8(b,a,w)   PI__W(b, 8,  vuint8_t,  uint8_t,  a,w)
#define PI__W16(b,a,w)  PI__W(b, 16, vuint16_t, uint16_t, a,w)
#define PI__W32(b,a,w)  PI__W(b, 32, vuint32_t, uint32_t, a,w)
#define PI__W64(b,a,w)  PI__W(b, 64, vuint64_t, uint64_t, a,w)

/* =========================================================================
 * WR — Write + Readback, compare with write_data (full mask)
 * ========================================================================= */
#define PI__WR(bus, bits, vtype, utype, addr, wd) \
    do { \
        const char* pi__f=__FILE__; int pi__l=__LINE__; \
        const char* pi__fn=__func__; \
        utype pi__wd  = (utype)(wd); \
        utype pi__msk = (utype)-1; \
        *(volatile vtype*)&(addr) = (vtype)pi__wd; \
        utype pi__rb  = (utype)(*(volatile vtype*)&(addr)); \
        pi__fail_status = 0; \
        if (pi__rb != pi__wd) { \
            pi__err_mismatch(bus,"PI_"bus"_WR"#bits,pi__f,pi__l,pi__fn, \
                (uint64_t)(uintptr_t)&(addr),(uint64_t)pi__rb, \
                (uint64_t)pi__wd,(uint64_t)pi__msk,bits,1,(uint64_t)pi__wd); \
            pi__increment_error(); \
        } \
    } while(0)

#define PI__WR8(b,a,w)   PI__WR(b, 8,  vuint8_t,  uint8_t,  a,w)
#define PI__WR16(b,a,w)  PI__WR(b, 16, vuint16_t, uint16_t, a,w)
#define PI__WR32(b,a,w)  PI__WR(b, 32, vuint32_t, uint32_t, a,w)
#define PI__WR64(b,a,w)  PI__WR(b, 64, vuint64_t, uint64_t, a,w)

/* =========================================================================
 * WRM — Write + Readback + Mask
 * ========================================================================= */
#define PI__WRM(bus, bits, vtype, utype, addr, wd, msk) \
    do { \
        const char* pi__f=__FILE__; int pi__l=__LINE__; \
        const char* pi__fn=__func__; \
        utype pi__wd  = (utype)(wd); \
        utype pi__msk = (utype)(msk); \
        *(volatile vtype*)&(addr) = (vtype)pi__wd; \
        utype pi__rb  = (utype)(*(volatile vtype*)&(addr)); \
        pi__fail_status = 0; \
        if ((pi__rb & pi__msk) != (pi__wd & pi__msk)) { \
            pi__err_mismatch(bus,"PI_"bus"_WRM"#bits,pi__f,pi__l,pi__fn, \
                (uint64_t)(uintptr_t)&(addr),(uint64_t)pi__rb, \
                (uint64_t)pi__wd,(uint64_t)pi__msk,bits,1,(uint64_t)pi__wd); \
            pi__increment_error(); \
        } \
    } while(0)

#define PI__WRM8(b,a,w,m)   PI__WRM(b, 8,  vuint8_t,  uint8_t,  a,w,m)
#define PI__WRM16(b,a,w,m)  PI__WRM(b, 16, vuint16_t, uint16_t, a,w,m)
#define PI__WRM32(b,a,w,m)  PI__WRM(b, 32, vuint32_t, uint32_t, a,w,m)
#define PI__WRM64(b,a,w,m)  PI__WRM(b, 64, vuint64_t, uint64_t, a,w,m)

/* =========================================================================
 * WRE — Write + Readback, compare with separate expect_data
 * ========================================================================= */
#define PI__WRE(bus, bits, vtype, utype, addr, wd, exp) \
    do { \
        const char* pi__f=__FILE__; int pi__l=__LINE__; \
        const char* pi__fn=__func__; \
        utype pi__wd  = (utype)(wd); \
        utype pi__exp = (utype)(exp); \
        utype pi__msk = (utype)-1; \
        *(volatile vtype*)&(addr) = (vtype)pi__wd; \
        utype pi__rb  = (utype)(*(volatile vtype*)&(addr)); \
        pi__fail_status = 0; \
        if (pi__rb != pi__exp) { \
            pi__err_mismatch(bus,"PI_"bus"_WRE"#bits,pi__f,pi__l,pi__fn, \
                (uint64_t)(uintptr_t)&(addr),(uint64_t)pi__rb, \
                (uint64_t)pi__exp,(uint64_t)pi__msk,bits,1,(uint64_t)pi__wd); \
            pi__increment_error(); \
        } \
    } while(0)

#define PI__WRE8(b,a,w,e)   PI__WRE(b, 8,  vuint8_t,  uint8_t,  a,w,e)
#define PI__WRE16(b,a,w,e)  PI__WRE(b, 16, vuint16_t, uint16_t, a,w,e)
#define PI__WRE32(b,a,w,e)  PI__WRE(b, 32, vuint32_t, uint32_t, a,w,e)
#define PI__WRE64(b,a,w,e)  PI__WRE(b, 64, vuint64_t, uint64_t, a,w,e)

/* =========================================================================
 * WREM — Write + Readback + Expect + Mask
 * ========================================================================= */
#define PI__WREM(bus, bits, vtype, utype, addr, wd, exp, msk) \
    do { \
        const char* pi__f=__FILE__; int pi__l=__LINE__; \
        const char* pi__fn=__func__; \
        utype pi__wd  = (utype)(wd); \
        utype pi__exp = (utype)(exp); \
        utype pi__msk = (utype)(msk); \
        *(volatile vtype*)&(addr) = (vtype)pi__wd; \
        utype pi__rb  = (utype)(*(volatile vtype*)&(addr)); \
        pi__fail_status = 0; \
        if ((pi__rb & pi__msk) != (pi__exp & pi__msk)) { \
            pi__err_mismatch(bus,"PI_"bus"_WREM"#bits,pi__f,pi__l,pi__fn, \
                (uint64_t)(uintptr_t)&(addr),(uint64_t)pi__rb, \
                (uint64_t)pi__exp,(uint64_t)pi__msk,bits,1,(uint64_t)pi__wd); \
            pi__increment_error(); \
        } \
    } while(0)

#define PI__WREM8(b,a,w,e,m)   PI__WREM(b, 8,  vuint8_t,  uint8_t,  a,w,e,m)
#define PI__WREM16(b,a,w,e,m)  PI__WREM(b, 16, vuint16_t, uint16_t, a,w,e,m)
#define PI__WREM32(b,a,w,e,m)  PI__WREM(b, 32, vuint32_t, uint32_t, a,w,e,m)
#define PI__WREM64(b,a,w,e,m)  PI__WREM(b, 64, vuint64_t, uint64_t, a,w,e,m)

/* =========================================================================
 * RMW — Read-Modify-Write
 * ========================================================================= */
#define PI__RMW(bus, bits, vtype, utype, addr, wd, msk) \
    do { \
        utype pi__msk = (utype)(msk); \
        utype pi__old = (utype)(*(volatile vtype*)&(addr)); \
        utype pi__nw  = (utype)((pi__old & ~pi__msk) | ((utype)(wd) & pi__msk)); \
        *(volatile vtype*)&(addr) = (vtype)pi__nw; \
        pi__fail_status = 0; \
    } while(0)

#define PI__RMW8(b,a,w,m)   PI__RMW(b, 8,  vuint8_t,  uint8_t,  a,w,m)
#define PI__RMW16(b,a,w,m)  PI__RMW(b, 16, vuint16_t, uint16_t, a,w,m)
#define PI__RMW32(b,a,w,m)  PI__RMW(b, 32, vuint32_t, uint32_t, a,w,m)
#define PI__RMW64(b,a,w,m)  PI__RMW(b, 64, vuint64_t, uint64_t, a,w,m)

/* =========================================================================
 * RMWR — Read-Modify-Write + Readback verify
 * ========================================================================= */
#define PI__RMWR(bus, bits, vtype, utype, addr, wd, msk) \
    do { \
        const char* pi__f=__FILE__; int pi__l=__LINE__; \
        const char* pi__fn=__func__; \
        utype pi__msk = (utype)(msk); \
        utype pi__old = (utype)(*(volatile vtype*)&(addr)); \
        utype pi__nw  = (utype)((pi__old & ~pi__msk) | ((utype)(wd) & pi__msk)); \
        *(volatile vtype*)&(addr) = (vtype)pi__nw; \
        utype pi__rb  = (utype)(*(volatile vtype*)&(addr)); \
        pi__fail_status = 0; \
        if ((pi__rb & pi__msk) != (pi__nw & pi__msk)) { \
            pi__err_mismatch(bus,"PI_"bus"_RMWR"#bits,pi__f,pi__l,pi__fn, \
                (uint64_t)(uintptr_t)&(addr),(uint64_t)pi__rb, \
                (uint64_t)pi__nw,(uint64_t)pi__msk,bits,1,(uint64_t)pi__nw); \
            pi__increment_error(); \
        } \
    } while(0)

#define PI__RMWR8(b,a,w,m)   PI__RMWR(b, 8,  vuint8_t,  uint8_t,  a,w,m)
#define PI__RMWR16(b,a,w,m)  PI__RMWR(b, 16, vuint16_t, uint16_t, a,w,m)
#define PI__RMWR32(b,a,w,m)  PI__RMWR(b, 32, vuint32_t, uint32_t, a,w,m)
#define PI__RMWR64(b,a,w,m)  PI__RMWR(b, 64, vuint64_t, uint64_t, a,w,m)

/* =========================================================================
 * WAIT_RE — Poll until exact match
 * ========================================================================= */
#define PI__WAIT_RE(bus, bits, vtype, utype, addr, exp, natt) \
    do { \
        const char* pi__f=__FILE__; int pi__l=__LINE__; \
        const char* pi__fn=__func__; \
        utype pi__exp = (utype)(exp); \
        uint16_t pi__na = (uint16_t)(natt); \
        utype pi__act; \
        uint16_t pi__cnt = 0; \
        int pi__ok = 0; \
        do { \
            pi__act = (utype)(*(volatile vtype*)&(addr)); \
            if (pi__act == pi__exp) { pi__ok=1; break; } \
            if (pi__na != 0) { pi__cnt++; if (pi__cnt >= pi__na) break; } \
        } while(1); \
        pi__fail_status = 0; \
        if (!pi__ok) { \
            pi__err_timeout(bus,"PI_"bus"_WAIT_RE"#bits,pi__f,pi__l,pi__fn, \
                (uint64_t)(uintptr_t)&(addr),(uint64_t)pi__act, \
                (uint64_t)pi__exp,(utype)-1,pi__na,bits); \
            pi__increment_error(); \
        } \
    } while(0)

#define PI__WAIT_RE8(b,a,e,n)   PI__WAIT_RE(b, 8,  vuint8_t,  uint8_t,  a,e,n)
#define PI__WAIT_RE16(b,a,e,n)  PI__WAIT_RE(b, 16, vuint16_t, uint16_t, a,e,n)
#define PI__WAIT_RE32(b,a,e,n)  PI__WAIT_RE(b, 32, vuint32_t, uint32_t, a,e,n)
#define PI__WAIT_RE64(b,a,e,n)  PI__WAIT_RE(b, 64, vuint64_t, uint64_t, a,e,n)

/* =========================================================================
 * WAIT_REM — Poll until masked match
 * ========================================================================= */
#define PI__WAIT_REM(bus, bits, vtype, utype, addr, exp, msk, natt) \
    do { \
        const char* pi__f=__FILE__; int pi__l=__LINE__; \
        const char* pi__fn=__func__; \
        utype pi__exp = (utype)(exp); \
        utype pi__msk = (utype)(msk); \
        uint16_t pi__na = (uint16_t)(natt); \
        utype pi__act; \
        uint16_t pi__cnt = 0; \
        int pi__ok = 0; \
        do { \
            pi__act = (utype)(*(volatile vtype*)&(addr)); \
            if ((pi__act&pi__msk)==(pi__exp&pi__msk)) { pi__ok=1; break; } \
            if (pi__na != 0) { pi__cnt++; if (pi__cnt >= pi__na) break; } \
        } while(1); \
        pi__fail_status = 0; \
        if (!pi__ok) { \
            pi__err_timeout(bus,"PI_"bus"_WAIT_REM"#bits,pi__f,pi__l,pi__fn, \
                (uint64_t)(uintptr_t)&(addr),(uint64_t)pi__act, \
                (uint64_t)pi__exp,(uint64_t)pi__msk,pi__na,bits); \
            pi__increment_error(); \
        } \
    } while(0)

#define PI__WAIT_REM8(b,a,e,m,n)   PI__WAIT_REM(b, 8,  vuint8_t,  uint8_t,  a,e,m,n)
#define PI__WAIT_REM16(b,a,e,m,n)  PI__WAIT_REM(b, 16, vuint16_t, uint16_t, a,e,m,n)
#define PI__WAIT_REM32(b,a,e,m,n)  PI__WAIT_REM(b, 32, vuint32_t, uint32_t, a,e,m,n)
#define PI__WAIT_REM64(b,a,e,m,n)  PI__WAIT_REM(b, 64, vuint64_t, uint64_t, a,e,m,n)

/* =========================================================================
 * BSET / BCLR / BINV — Bit operations (Read-Modify-Write)
 * ========================================================================= */
#define PI__BSET(bus, bits, vtype, utype, addr, msk) \
    do { \
        utype pi__m=(utype)(msk); \
        *(volatile vtype*)&(addr)=(vtype)((utype)(*(volatile vtype*)&(addr))|pi__m); \
        pi__fail_status=0; \
    } while(0)

#define PI__BCLR(bus, bits, vtype, utype, addr, msk) \
    do { \
        utype pi__m=(utype)(msk); \
        *(volatile vtype*)&(addr)=(vtype)((utype)(*(volatile vtype*)&(addr))&~pi__m); \
        pi__fail_status=0; \
    } while(0)

#define PI__BINV(bus, bits, vtype, utype, addr, msk) \
    do { \
        utype pi__m=(utype)(msk); \
        *(volatile vtype*)&(addr)=(vtype)((utype)(*(volatile vtype*)&(addr))^pi__m); \
        pi__fail_status=0; \
    } while(0)

#define PI__BSET8(b,a,m)   PI__BSET(b, 8,  vuint8_t,  uint8_t,  a,m)
#define PI__BSET16(b,a,m)  PI__BSET(b, 16, vuint16_t, uint16_t, a,m)
#define PI__BSET32(b,a,m)  PI__BSET(b, 32, vuint32_t, uint32_t, a,m)
#define PI__BSET64(b,a,m)  PI__BSET(b, 64, vuint64_t, uint64_t, a,m)

#define PI__BCLR8(b,a,m)   PI__BCLR(b, 8,  vuint8_t,  uint8_t,  a,m)
#define PI__BCLR16(b,a,m)  PI__BCLR(b, 16, vuint16_t, uint16_t, a,m)
#define PI__BCLR32(b,a,m)  PI__BCLR(b, 32, vuint32_t, uint32_t, a,m)
#define PI__BCLR64(b,a,m)  PI__BCLR(b, 64, vuint64_t, uint64_t, a,m)

#define PI__BINV8(b,a,m)   PI__BINV(b, 8,  vuint8_t,  uint8_t,  a,m)
#define PI__BINV16(b,a,m)  PI__BINV(b, 16, vuint16_t, uint16_t, a,m)
#define PI__BINV32(b,a,m)  PI__BINV(b, 32, vuint32_t, uint32_t, a,m)
#define PI__BINV64(b,a,m)  PI__BINV(b, 64, vuint64_t, uint64_t, a,m)

/* =========================================================================
 * RERR / WERR — Access expecting bus error response
 * The C macro performs the access; the SV protocol checker on the bus
 * wire verifies HRESP=ERROR / PSLVERR=1 / RRESP=SLVERR|DECERR.
 * ========================================================================= */
#define PI__RERR(bus, bits, vtype, utype, addr) \
    do { \
        volatile utype pi__dummy; \
        pi__dummy = (utype)(*(volatile vtype*)&(addr)); \
        (void)pi__dummy; \
        pi__fail_status = 0; \
    } while(0)

#define PI__WERR(bus, bits, vtype, utype, addr, wd) \
    do { \
        *(volatile vtype*)&(addr) = (vtype)(utype)(wd); \
        pi__fail_status = 0; \
    } while(0)

#define PI__RERR8(b,a)    PI__RERR(b, 8,  vuint8_t,  uint8_t,  a)
#define PI__RERR16(b,a)   PI__RERR(b, 16, vuint16_t, uint16_t, a)
#define PI__RERR32(b,a)   PI__RERR(b, 32, vuint32_t, uint32_t, a)
#define PI__RERR64(b,a)   PI__RERR(b, 64, vuint64_t, uint64_t, a)

#define PI__WERR8(b,a,w)  PI__WERR(b, 8,  vuint8_t,  uint8_t,  a,w)
#define PI__WERR16(b,a,w) PI__WERR(b, 16, vuint16_t, uint16_t, a,w)
#define PI__WERR32(b,a,w) PI__WERR(b, 32, vuint32_t, uint32_t, a,w)
#define PI__WERR64(b,a,w) PI__WERR(b, 64, vuint64_t, uint64_t, a,w)

/* =========================================================================
 * WCK / WCKM — Write and Check (SV-side data verification)
 *
 * C performs the write then triggers the read bus transaction.
 * C DISCARDS the returned value — it must not be compared in C because
 * an X/Z on HRDATA/PRDATA/RDATA would be silently collapsed to 0 or 1
 * by the bus functional model before reaching the C volatile read.
 *
 * The SV WCK monitor (pi_wck_mon_*.sv) is self-contained:
 *   1. It latches the written value from the write bus transaction.
 *   2. It captures the data bus wire on the subsequent read transaction.
 *   3. It calls $isunknown() — catches uninitialised/floating registers.
 *   4. It performs the masked comparison in SV where 4-state logic exists.
 *   5. On failure: fires $error in the simulator log AND increments the
 *      SV_ERR_COUNT register (PI_COMM_SVERR) readable by C at shutdown.
 *
 * The WCK monitor excludes accesses to the PI_COMM_BASE range so that
 * communication slave register accesses between the write and read do
 * not corrupt its write-address latch.
 * ========================================================================= */
#define PI__WCK(bus, bits, vtype, utype, addr, wd) \
    do { \
        utype pi__wd = (utype)(wd); \
        *(volatile vtype*)&(addr) = (vtype)pi__wd;  /* write */ \
        (void)(*(volatile vtype*)&(addr));           /* read — SV checks bus wire */ \
        pi__fail_status = 0; \
    } while(0)

#define PI__WCKM(bus, bits, vtype, utype, addr, wd, msk) \
    do { \
        utype pi__wd = (utype)(wd); \
        *(volatile vtype*)&(addr) = (vtype)pi__wd;  /* write */ \
        (void)(*(volatile vtype*)&(addr));           /* read — SV checks bus wire */ \
        pi__fail_status = 0; \
    } while(0)

#define PI__WCK8(b,a,w)     PI__WCK(b,  8, vuint8_t,  uint8_t,  a,w)
#define PI__WCK16(b,a,w)    PI__WCK(b, 16, vuint16_t, uint16_t, a,w)
#define PI__WCK32(b,a,w)    PI__WCK(b, 32, vuint32_t, uint32_t, a,w)
#define PI__WCK64(b,a,w)    PI__WCK(b, 64, vuint64_t, uint64_t, a,w)

#define PI__WCKM8(b,a,w,m)  PI__WCKM(b,  8, vuint8_t,  uint8_t,  a,w,m)
#define PI__WCKM16(b,a,w,m) PI__WCKM(b, 16, vuint16_t, uint16_t, a,w,m)
#define PI__WCKM32(b,a,w,m) PI__WCKM(b, 32, vuint32_t, uint32_t, a,w,m)
#define PI__WCKM64(b,a,w,m) PI__WCKM(b, 64, vuint64_t, uint64_t, a,w,m)

/* =========================================================================
 * REI — Read + Expect + Ignore  (naming alias for REM)
 *
 *  The "I" (Ignore) notation selects only the bits that are set to 1 in
 * the 'cmp' mask.
 * This is semantically identical to PI__REM.
 * ========================================================================= */
#define PI__REI(bus, bits, vtype, utype, addr, exp, cmp) \
    PI__REM(bus, bits, vtype, utype, addr, exp, cmp)

#define PI__REI8(b,a,e,c)   PI__REI(b, 8,  vuint8_t,  uint8_t,  a,e,c)
#define PI__REI16(b,a,e,c)  PI__REI(b, 16, vuint16_t, uint16_t, a,e,c)
#define PI__REI32(b,a,e,c)  PI__REI(b, 32, vuint32_t, uint32_t, a,e,c)
#define PI__REI64(b,a,e,c)  PI__REI(b, 64, vuint64_t, uint64_t, a,e,c)

/* =========================================================================
 * WRI — Write + Readback + Ignore  (alias for current WRM)
 *
 * Compare readback with write_data, masking with 'cmp'.  This is the
 * "Ignore" naming convention.  Semantically
 * identical to the current PI__WRM.
 * ========================================================================= */
#define PI__WRI(bus, bits, vtype, utype, addr, wd, cmp) \
    PI__WRM(bus, bits, vtype, utype, addr, wd, cmp)

#define PI__WRI8(b,a,w,c)   PI__WRI(b, 8,  vuint8_t,  uint8_t,  a,w,c)
#define PI__WRI16(b,a,w,c)  PI__WRI(b, 16, vuint16_t, uint16_t, a,w,c)
#define PI__WRI32(b,a,w,c)  PI__WRI(b, 32, vuint32_t, uint32_t, a,w,c)
#define PI__WRI64(b,a,w,c)  PI__WRI(b, 64, vuint64_t, uint64_t, a,w,c)

/* =========================================================================
 * WREI — Write + Readback + Expect + Ignore  (alias for current WREM)
 *
 * Compare readback with separate expect_data, masking with 'cmp'.
 * Semantically identical to the current PI__WREM.
 * ========================================================================= */
#define PI__WREI(bus, bits, vtype, utype, addr, wd, exp, cmp) \
    PI__WREM(bus, bits, vtype, utype, addr, wd, exp, cmp)

#define PI__WREI8(b,a,w,e,c)   PI__WREI(b, 8,  vuint8_t,  uint8_t,  a,w,e,c)
#define PI__WREI16(b,a,w,e,c)  PI__WREI(b, 16, vuint16_t, uint16_t, a,w,e,c)
#define PI__WREI32(b,a,w,e,c)  PI__WREI(b, 32, vuint32_t, uint32_t, a,w,e,c)
#define PI__WREI64(b,a,w,e,c)  PI__WREI(b, 64, vuint64_t, uint64_t, a,w,e,c)

/* =========================================================================
 * WRMR — Write + Readback + Mask + Retain  (strict WRM)
 *
 * Implements the stricter retain semantics:
 *   (a) Read original value before write
 *   (b) Compute expected = (wdata & mask) | (original & ~mask)
 *   (c) Write wdata, read back, compare full readback against expected
 *
 * This verifies BOTH that writable bits (mask=1) contain the written data
 * AND that non-writable bits (mask=0) retained their original value.
 *
 * Use WRMR when you need to confirm read-only or status bits did not change
 * as a side-effect of the write.  Use the standard WRM (or WRI) when you
 * only care that the writable bits were stored correctly.
 * ========================================================================= */
#define PI__WRMR(bus, bits, vtype, utype, addr, wd, msk) \
    do { \
        const char* pi__f=__FILE__; int pi__l=__LINE__; \
        const char* pi__fn=__func__; \
        utype pi__wd  = (utype)(wd); \
        utype pi__msk = (utype)(msk); \
        utype pi__old = (utype)(*(volatile vtype*)&(addr)); \
        *(volatile vtype*)&(addr) = (vtype)pi__wd; \
        utype pi__rb  = (utype)(*(volatile vtype*)&(addr)); \
        utype pi__exp = (utype)((pi__wd & pi__msk) | (pi__old & ~pi__msk)); \
        pi__fail_status = 0; \
        if (pi__rb != pi__exp) { \
            pi__err_mismatch(bus,"PI_"bus"_WRMR"#bits,pi__f,pi__l,pi__fn, \
                (uint64_t)(uintptr_t)&(addr),(uint64_t)pi__rb, \
                (uint64_t)pi__exp,(utype)-1,bits,1,(uint64_t)pi__wd); \
            pi__increment_error(); \
        } \
    } while(0)

#define PI__WRMR8(b,a,w,m)   PI__WRMR(b, 8,  vuint8_t,  uint8_t,  a,w,m)
#define PI__WRMR16(b,a,w,m)  PI__WRMR(b, 16, vuint16_t, uint16_t, a,w,m)
#define PI__WRMR32(b,a,w,m)  PI__WRMR(b, 32, vuint32_t, uint32_t, a,w,m)
#define PI__WRMR64(b,a,w,m)  PI__WRMR(b, 64, vuint64_t, uint64_t, a,w,m)

/* =========================================================================
 * RMWRE — Read-Modify-Write + Readback + Expect
 *
 * Performs RMW, then reads back and compares against a separate expected
 * value (exp).  This is different from RMWR (which compares against the
 * computed new value).  Use when the register has side-effects where the
 * readback value differs from the written value in a known way.
 * ========================================================================= */
#define PI__RMWRE(bus, bits, vtype, utype, addr, wd, msk, exp) \
    do { \
        const char* pi__f=__FILE__; int pi__l=__LINE__; \
        const char* pi__fn=__func__; \
        utype pi__msk = (utype)(msk); \
        utype pi__old = (utype)(*(volatile vtype*)&(addr)); \
        utype pi__nw  = (utype)((pi__old & ~pi__msk) | ((utype)(wd) & pi__msk)); \
        utype pi__exp = (utype)(exp); \
        *(volatile vtype*)&(addr) = (vtype)pi__nw; \
        utype pi__rb  = (utype)(*(volatile vtype*)&(addr)); \
        pi__fail_status = 0; \
        if (pi__rb != pi__exp) { \
            pi__err_mismatch(bus,"PI_"bus"_RMWRE"#bits,pi__f,pi__l,pi__fn, \
                (uint64_t)(uintptr_t)&(addr),(uint64_t)pi__rb, \
                (uint64_t)pi__exp,(utype)-1,bits,1,(uint64_t)pi__nw); \
            pi__increment_error(); \
        } \
    } while(0)

#define PI__RMWRE8(b,a,w,m,e)   PI__RMWRE(b, 8,  vuint8_t,  uint8_t,  a,w,m,e)
#define PI__RMWRE16(b,a,w,m,e)  PI__RMWRE(b, 16, vuint16_t, uint16_t, a,w,m,e)
#define PI__RMWRE32(b,a,w,m,e)  PI__RMWRE(b, 32, vuint32_t, uint32_t, a,w,m,e)
#define PI__RMWRE64(b,a,w,m,e)  PI__RMWRE(b, 64, vuint64_t, uint64_t, a,w,m,e)

/* =========================================================================
 * BAND — Bitwise AND  (Read & mask → Write)
 *
 * Performs a read-modify-write that clears bits outside the mask.
 *   location = location & mask
 *
 * Unlike BCLR which clears specific bits, BAND retains only the bits
 * selected by mask and clears all others.
 * ========================================================================= */
#define PI__BAND(bus, bits, vtype, utype, addr, msk) \
    do { \
        utype pi__m = (utype)(msk); \
        *(volatile vtype*)&(addr) = \
            (vtype)((utype)(*(volatile vtype*)&(addr)) & pi__m); \
        pi__fail_status = 0; \
    } while(0)

#define PI__BAND8(b,a,m)   PI__BAND(b, 8,  vuint8_t,  uint8_t,  a,m)
#define PI__BAND16(b,a,m)  PI__BAND(b, 16, vuint16_t, uint16_t, a,m)
#define PI__BAND32(b,a,m)  PI__BAND(b, 32, vuint32_t, uint32_t, a,m)
#define PI__BAND64(b,a,m)  PI__BAND(b, 64, vuint64_t, uint64_t, a,m)

/* =========================================================================
 * POLL — Infinite polling loop  (no max-attempts parameter)
 *
 * Reads the register repeatedly until actual == expected.  There is no
 * timeout — the loop runs until the condition is met or the simulation
 * is terminated externally (e.g., by a SV watchdog timer or $finish).
 *
 * INFO messages are printed before and after the poll loop per the
 * this API.
 *
 * For a polling variant WITH a max-attempts parameter, use WAIT_RE.
 * ========================================================================= */
#define PI__POLL(bus, bits, vtype, utype, addr, exp) \
    do { \
        const char* pi__f=__FILE__; int pi__l=__LINE__; \
        const char* pi__fn=__func__; \
        utype pi__exp = (utype)(exp); \
        utype pi__act; \
        fprintf(stderr, \
            "[PI INFO ][%s] POLL start: waiting for 0x%0*" PRIX64 \
            " == 0x%0*" PRIX64 "  (%s:%d %s)\n", \
            bus, bits/4, (uint64_t)(uintptr_t)&(addr), \
            bits/4, (uint64_t)pi__exp, pi__f, pi__l, pi__fn); \
        fflush(stderr); \
        do { \
            pi__act = (utype)(*(volatile vtype*)&(addr)); \
        } while (pi__act != pi__exp); \
        fprintf(stderr, \
            "[PI INFO ][%s] POLL done : value at 0x%0*" PRIX64 \
            " == 0x%0*" PRIX64 "  (%s:%d %s)\n", \
            bus, bits/4, (uint64_t)(uintptr_t)&(addr), \
            bits/4, (uint64_t)pi__exp, pi__f, pi__l, pi__fn); \
        fflush(stderr); \
        pi__fail_status = 0; \
    } while(0)

#define PI__POLL8(b,a,e)   PI__POLL(b, 8,  vuint8_t,  uint8_t,  a,e)
#define PI__POLL16(b,a,e)  PI__POLL(b, 16, vuint16_t, uint16_t, a,e)
#define PI__POLL32(b,a,e)  PI__POLL(b, 32, vuint32_t, uint32_t, a,e)
#define PI__POLL64(b,a,e)  PI__POLL(b, 64, vuint64_t, uint64_t, a,e)

/* =========================================================================
 * POLLI — Infinite masked polling  (no max-attempts parameter)
 *
 * Reads the register repeatedly until (actual & mask) == (expected & mask).
 * Same as POLL but with a compare mask.
 *
 * INFO messages are printed before and after the poll loop.
 * For a masked polling variant WITH a max-attempts parameter, use WAIT_REM.
 * ========================================================================= */
#define PI__POLLI(bus, bits, vtype, utype, addr, exp, msk) \
    do { \
        const char* pi__f=__FILE__; int pi__l=__LINE__; \
        const char* pi__fn=__func__; \
        utype pi__exp = (utype)(exp); \
        utype pi__msk = (utype)(msk); \
        utype pi__act; \
        fprintf(stderr, \
            "[PI INFO ][%s] POLLI start: waiting for (0x%0*" PRIX64 \
            " & 0x%0*" PRIX64 ") == (0x%0*" PRIX64 \
            " & 0x%0*" PRIX64 ")  (%s:%d %s)\n", \
            bus, bits/4, (uint64_t)(uintptr_t)&(addr), \
            bits/4, (uint64_t)pi__msk, \
            bits/4, (uint64_t)pi__exp, bits/4, (uint64_t)pi__msk, \
            pi__f, pi__l, pi__fn); \
        fflush(stderr); \
        do { \
            pi__act = (utype)(*(volatile vtype*)&(addr)); \
        } while ((pi__act & pi__msk) != (pi__exp & pi__msk)); \
        fprintf(stderr, \
            "[PI INFO ][%s] POLLI done : value at 0x%0*" PRIX64 \
            " now matches   (%s:%d %s)\n", \
            bus, bits/4, (uint64_t)(uintptr_t)&(addr), \
            pi__f, pi__l, pi__fn); \
        fflush(stderr); \
        pi__fail_status = 0; \
    } while(0)

#define PI__POLLI8(b,a,e,m)   PI__POLLI(b, 8,  vuint8_t,  uint8_t,  a,e,m)
#define PI__POLLI16(b,a,e,m)  PI__POLLI(b, 16, vuint16_t, uint16_t, a,e,m)
#define PI__POLLI32(b,a,e,m)  PI__POLLI(b, 32, vuint32_t, uint32_t, a,e,m)
#define PI__POLLI64(b,a,e,m)  PI__POLLI(b, 64, vuint64_t, uint64_t, a,e,m)

#endif /* PI_REG_CORE_H */
