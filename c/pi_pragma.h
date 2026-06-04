/* SPDX-License-Identifier: Apache-2.0 */
/* Copyright 2026 thcoura */
/*
 * pi_pragma.h — Compiler pragmas, type-casting, and address-manipulation
 *               macros for the PI C/SV Verification API.
 *
 * The "PI" prefix stands for "Programmable Interface".
 *
 * This header provides the following address/cast helper macros:
 *
 *   NULL          — null pointer constant
 *   REG8..REG64   — integer-constant-to-addressable-memory-location
 *   OFFSET8..64   — byte-offset addressing from a base location
 *   CAST          — simple type casting (value resize/truncate)
 *   RECAST        — type re-casting / type punning (reinterpret bit pattern)
 *   VRCAST        — volatile type re-casting (for MMIO locations)
 *
 * Include via pi_capi.h — do not include directly.
 */

#ifndef PI_PRAGMA_H
#define PI_PRAGMA_H

#include "pi_types.h"

/* =========================================================================
 * NULL — null pointer constant
 *
 * Provided for portability.  If the toolchain already defines NULL this
 * definition is bypassed (the standard NULL may be ((void*)0) or plain 0;
 * either is acceptable for all PI API usage).
 * ========================================================================= */
#ifndef PI_NULL
#  define PI_NULL  ((void*)0)
#endif

/* =========================================================================
 * REG<N>(value) — Convert an integer constant or variable to an addressable
 *              memory-mapped I/O location.
 *
 * These macros perform the equivalent of a C pointer cast from an integer
 * address to a volatile-qualified typed pointer, then dereference.
 *
 *   REG8(0x40001000)   →  (*((volatile uint8_t*)(uintptr_t)0x40001000))
 *   REG32(0x40001000)  →  (*((volatile uint32_t*)(uintptr_t)0x40001000))
 *
 * Use REG<N> when you need to access a register at a known absolute address
 * without first declaring a #define or extern variable.  The result is an
 * lvalue that can be read or written.
 *
 * Example:
 *   PI_APB_RE32(REG32(UART_BASE + 0x00), 0x00000003u);
 * ========================================================================= */
#define REG8(value)   (*((volatile uint8_t*)(uintptr_t)(value)))
#define REG16(value)  (*((volatile uint16_t*)(uintptr_t)(value)))
#define REG32(value)  (*((volatile uint32_t*)(uintptr_t)(value)))
#define REG64(value)  (*((volatile uint64_t*)(uintptr_t)(value)))
#define REG(type, value) (*((volatile type*)(uintptr_t)(value)))

/* =========================================================================
 * OFFSET<N>(location, offset) — Byte-offset addressing from a base location.
 *
 * Treats 'location' as a byte array base and returns the <N>-bit value at
 * byte-offset 'offset' from that base.  The offset is in bytes, not words.
 *
 * Example (little-endian 32-bit word at 0x80000000 = 0x12345678):
 *   OFFSET8 (REG32(0x80000000), 0)  → 0x78
 *   OFFSET8 (REG32(0x80000000), 1)  → 0x56
 *   OFFSET16(REG32(0x80000000), 0)  → 0x5678
 *   OFFSET32(REG32(0x80000000), 0)  → 0x12345678
 * ========================================================================= */
#define OFFSET8(loc, off) \
    (*((volatile uint8_t*)(((volatile uint8_t*)(&(loc))) + (off))))
#define OFFSET16(loc, off) \
    (*((volatile uint16_t*)(((volatile uint8_t*)(&(loc))) + (off))))
#define OFFSET32(loc, off) \
    (*((volatile uint32_t*)(((volatile uint8_t*)(&(loc))) + (off))))
#define OFFSET64(loc, off) \
    (*((volatile uint64_t*)(((volatile uint8_t*)(&(loc))) + (off))))

/* =========================================================================
 * CAST(type, value) — Simple type casting.
 *
 * Resizes or reinterprets a *value*.  If you cast 32→8, the compiler reads
 * all 32 bits and discards the upper 24.  Suitable for making the compiler
 * accept a narrower/wider type where truncation/extension is acceptable.
 *
 * Example:
 *   uint8_t byte = CAST(uint8_t, some_32bit_val);
 * ========================================================================= */
#define CAST(type, value)  ((type)(value))

/* =========================================================================
 * RECAST(type, arg) — Type re-casting (type punning, reinterpret_cast).
 *
 * Changes how you *access* a memory location without changing the bits.
 * If you recast a uint32_t location to uint8_t, only 8 bits are read from
 * that location — no truncation of a wider read occurs.
 *
 * DANGER: This violates C's strict-aliasing rules.  It works correctly on
 * all major embedded compilers (GCC, Clang, IAR, ARMCC) when compiling for
 * bare-metal or freestanding targets with -fno-strict-aliasing.  For hosted
 * environments, ensure strict-aliasing is disabled or use a union.
 *
 * Example:
 *   uint32_t reg32 = 0x12345678;
 *   uint8_t  lo_byte = RECAST(uint8_t, reg32);   // reads 8 bits from &reg32
 * ========================================================================= */
#define RECAST(type, arg)   (*((type*)(&(arg))))

/* =========================================================================
 * VRCAST(type, arg) — Volatile type re-casting.
 *
 * Like RECAST but adds volatile qualification.  Use when the target
 * location is in MMIO space and the compiler must not optimize away or
 * reorder the access.
 *
 * Example:
 *   uint32_t mmio_reg;
 *   uint8_t  status_byte = VRCAST(uint8_t, mmio_reg);
 * ========================================================================= */
#define VRCAST(type, arg)   (*((volatile type*)(&(arg))))

#endif /* PI_PRAGMA_H */
