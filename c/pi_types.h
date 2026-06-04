/* SPDX-License-Identifier: Apache-2.0 */
/* Copyright 2026 thcoura */
/*
 * pi_types.h — Fundamental type definitions for the PI C/SV API
 *
 * All volatile-qualified types used by the register-access macros are
 * defined here.  Bring in <stdint.h> (ISO C99) for the fixed-width
 * integer primitives and add the volatile overlay types required for
 * every memory-mapped register location.
 *
 * Include order:  always included first via pi_capi.h.
 *
 * The "PI" prefix stands for "Programmable Interface".
 */

#ifndef PI_TYPES_H
#define PI_TYPES_H

#include <stdint.h>
#include <stddef.h>   /* uintptr_t on older toolchains */

/* -------------------------------------------------------------------------
 * Volatile-qualified fixed-width signed types
 * Used exclusively for memory-mapped register locations that may change
 * outside the compiler's knowledge (hardware writes, DMA, interrupt).
 * ------------------------------------------------------------------------- */
typedef volatile  int8_t   vint8_t;
typedef volatile  int16_t  vint16_t;
typedef volatile  int32_t  vint32_t;
typedef volatile  int64_t  vint64_t;

/* -------------------------------------------------------------------------
 * Volatile-qualified fixed-width unsigned types
 * Same purpose as above; unsigned variants are strongly preferred for
 * register manipulation because sign-extension of shift/mask operations
 * on signed values is undefined in C.
 * ------------------------------------------------------------------------- */
typedef volatile uint8_t   vuint8_t;
typedef volatile uint16_t  vuint16_t;
typedef volatile uint32_t  vuint32_t;
typedef volatile uint64_t  vuint64_t;

/* -------------------------------------------------------------------------
 * Volatile-qualified machine-width types — for counters and flags that
 * may be accessed from multiple contexts (main loop + ISR).
 * ------------------------------------------------------------------------- */
typedef volatile unsigned int  vuint_t;
typedef volatile signed int    vint_t;

/* -------------------------------------------------------------------------
 * String type — const pointer to null-terminated character array.
 * Used as the message and identifier argument type across the API.
 * ------------------------------------------------------------------------- */
typedef const char*  str_t;

/* -------------------------------------------------------------------------
 * Address type — pointer-width unsigned integer.
 * Used as the canonical address representation (alias for pi_addr_t).
 * ------------------------------------------------------------------------- */
typedef uintptr_t  addr_t;

/* -------------------------------------------------------------------------
 * Unsigned / signed machine-width integer (for counters, indices, etc.).
 * ------------------------------------------------------------------------- */
typedef unsigned int  uint_t;
typedef signed int    int_t;

/* -------------------------------------------------------------------------
 * Communication resource type — used for trigger, mailbox, and barrier
 * indices.  32-bit unsigned to match the communication slave register width.
 * ------------------------------------------------------------------------- */
typedef uint32_t  pi_comm_t;

/* -------------------------------------------------------------------------
 * Time type — signed 32-bit for delay and timestamp values.
 * Signed so timestamps can be added, subtracted, and compared safely.
 * ------------------------------------------------------------------------- */
typedef int32_t  pi_time_t;

/* -------------------------------------------------------------------------
 * Floating-point types — IEEE 754 binary32 and binary64.
 * ------------------------------------------------------------------------- */
typedef float   float32_t;
typedef double  float64_t;

/* -------------------------------------------------------------------------
 * Volatile-qualified floating-point types — for memory-mapped registers
 * that hold floating-point representations (e.g., FPU control registers).
 * ------------------------------------------------------------------------- */
typedef volatile float   vfloat32_t;
typedef volatile double  vfloat64_t;

/* -------------------------------------------------------------------------
 * Placeholder fixed-point and half-precision types.
 *
 * These are provided for forward compatibility with embedded DSP and
 * graphics applications.  They map to the nearest available integer width;
 * actual fixed-point precision is implementation-defined and the user
 * must verify the mapping for their target compiler.
 *
 *   float16_t — half-precision float (binary16)      → uint16_t
 *   fract8_t  — signed short _Fract   (8 bits)       → int8_t
 *   fract16_t — signed _Fract        (16 bits)       → int16_t
 *   fract24_t — signed long _Fract   (24 bits)       → int32_t
 *   accum16_t — signed short _Accum  (16 bits)       → int16_t
 *   accum24_t — signed _Accum       (24 bits)        → int32_t
 *   accum32_t — signed long _Accum  (32 bits)        → int32_t
 * ------------------------------------------------------------------------- */
typedef uint16_t  float16_t;
typedef int8_t    fract8_t;
typedef int16_t   fract16_t;
typedef int32_t   fract24_t;
typedef int16_t   accum16_t;
typedef int32_t   accum24_t;
typedef int32_t   accum32_t;

/* -------------------------------------------------------------------------
 * Address type (internal)
 * Used by PI_SHOWA() to display pointer-width address values.
 * addr_t (above) is the public alias; pi_addr_t is the canonical name.
 * ------------------------------------------------------------------------- */
typedef uintptr_t  pi_addr_t;

/* -------------------------------------------------------------------------
 * Testbench communication handle types
 * Flags  : single-bit status channels (C↔TB direction, one-way each).
 * Triggers: timing channels (C↔TB direction, one-way each).
 * Mailboxes: data+timing channels (C↔TB direction, one-way each).
 * All are 16-bit unsigned to support up to 65 535 resources.
 * ------------------------------------------------------------------------- */
typedef uint16_t pi_flag_t;
typedef uint16_t pi_trigger_t;
typedef uint16_t pi_mailbox_t;

/* -------------------------------------------------------------------------
 * Global error-tracking state  (defined in one translation unit via
 * pi_capi.h when PI_CAPI_IMPLEMENTATION is defined before that include)
 * ------------------------------------------------------------------------- */
#ifdef PI_CAPI_IMPLEMENTATION
volatile uint16_t pi__error_count = 0;   /* saturates at 15 before abort   */
volatile uint8_t  pi__fail_status = 0;   /* 1 = last macro detected a fault */
volatile uint8_t  pi__exit_code   = 0;   /* ORed exit code                  */
#else
extern volatile uint16_t pi__error_count;
extern volatile uint8_t  pi__fail_status;
extern volatile uint8_t  pi__exit_code;
#endif

/* -------------------------------------------------------------------------
 * Exit code constants
 * Top nibble encodes the reason; bottom nibble holds error count (≤15).
 * ------------------------------------------------------------------------- */
#define PI_EXIT_CODE_FATAL      ((uint8_t)0x10u)   /* FATAL macro called        */
#define PI_EXIT_CODE_MAX_ERROR  ((uint8_t)0x20u)   /* error-count limit reached */
#define PI_EXIT_CODE_UNINT      ((uint8_t)0x30u)   /* unexpected interrupt       */

/* Maximum number of non-fatal errors before the test is forcibly aborted.
 * Override by defining PI_MAX_ERRORS before including pi_capi.h.          */
#ifndef PI_MAX_ERRORS
#define PI_MAX_ERRORS  15u
#endif

#endif /* PI_TYPES_H */
