# Programmable Interface C/SV Verification API  --  User Guide

> A portable, memory-mapped C and SystemVerilog infrastructure for hardware register-access stimulus verification across all six supported bus protocols.

## Table of Contents

1. [Overview](#1-overview)
2. [Architecture](#2-architecture)
3. [Installation](#3-installation)
4. [C-Side Quick Start](#4-c-side-quick-start)
5. [Type Definitions](#5-type-definitions)
6. [Naming Convention](#6-naming-convention)
7. [Read Macros](#7-read-macros)
8. [Write Macros](#8-write-macros)
9. [Write-and-Check Macros (WCK / WCKM)](#9-write-and-check-macros-wck--wckm)
10. [Read-Modify-Write Macros](#10-read-modify-write-macros)
11. [Polling Macros](#11-polling-macros)
12. [Bit-Operation Macros](#12-bit-operation-macros)
13. [Range-Check Macros](#13-range-check-macros)
14. [Error-Response Macros](#14-error-response-macros)
15. [Messaging Macros](#15-messaging-macros)
16. [Testbench Communication](#16-testbench-communication)
17. [Interrupt Service Routine Macros](#17-interrupt-service-routine-macros)
18. [Error Tracking and Exit Codes](#18-error-tracking-and-exit-codes)
19. [SV Protocol Checkers](#19-sv-protocol-checkers)
20. [WCK Architecture  --  Why SV Does the Comparison](#20-wck-architecture--why-sv-does-the-comparison)
21. [Communication Slave  --  Address Map](#21-communication-slave--address-map)
22. [IP-Specific Connection File](#22-ip-specific-connection-file)
23. [Complete Example Test](#23-complete-example-test)
24. [Quick-Reference Card](#24-quick-reference-card)
25. [Communication Channel Configuration Files](#25-communication-channel-configuration-files)
26. [Complete Message Output Reference](#26-complete-message-output-reference)
27. [Ignore-Variant Macros (REI / WRI / WREI)](#27-ignore-variant-macros-rei--wri--wrei)
28. [Write-and-Retain Macro (WRMR)](#28-write-and-retain-macro-wrmr)
29. [Infinite Polling Macros (POLL / POLLI)](#29-infinite-polling-macros-poll--polli)
30. [Barrier Macros](#30-barrier-macros)
31. [Timing Delay Macros](#31-timing-delay-macros)
32. [Random-Number Macros](#32-random-number-macros)
33. [Pragma and Cast Macros](#33-pragma-and-cast-macros)
34. [Sequence-Launching Macros](#34-sequence-launching-macros)
35. [Messaging Reference  --  All Variants](#35-messaging-reference--all-variants)

---

## 1. Overview

The **PI C/SV Verification API** is a joint C and SystemVerilog infrastructure for writing hardware register-access stimulus that:

- Covers all six supported bus protocols: **AHB, APB, AXI3, AXI4, AXI4-Stream, ACE**
- Supports an IP with **multiple connections of the same bus type** through an IP-specific connection file
- Detects **X/Z (undefined/high-impedance) values** on the physical bus wire in SystemVerilog before they can silently corrupt C comparisons
- Produces **extremely verbose, diagnostic-quality error messages** in both the C stderr log and the simulator log
- Works identically under **VCS, Questa, and Xcelium**  --  no simulator-specific API, no DPI-C
- Is portable to **FPGA emulation and hardware testers**  --  communication is through ordinary bus transactions

### Why no DPI-C?

DPI-C blocking tasks have subtly different scheduling semantics across the three major simulators. Additionally, C stimulus running on a virtual processor (ISS) inside the simulator **cannot call DPI-C functions**  --  it executes as processor instructions, not as native host code. The memory-mapped approach used here is the only mechanism that works correctly in all environments.

---

## 2. Architecture

```
+-----------------------------------------------------------------------+
|  C Stimulus  (your test code)                                         |
|                                                                       |
|    PI_AHB_WCK32(DUT_REG, 0x3)        PI_FLAG_WAIT(DONE_FLAG, 1)       |
|           |                                      |                    |
|  volatile write to DUT register       volatile write to PI_COMM_BASE  |
|  volatile read  from DUT register     volatile read  from PI_COMM_BASE|
+----------+--------------------------------------+---------------------+
           |  bus transactions to DUT            |  bus transactions to
           |  (through ISS or BFM)               |  testbench comm slave
           v                                     v
+--------------------+          +------------------------------------------+
|  RTL DUT           |          |  pi_comm_slave.sv  (at PI_COMM_BASE)      |
|  (AHB/APB/AXI4     |          |                                           |
|   registers)       |          |  FLAG[n]      -- sticky 1-bit channel     |
+----------+---------+          |  TRIGGER[n]   -- self-clearing event      |
           | (bus wires         |  MB_DATA_LO/HI[n] -- 64-bit mailbox data  |
           |  observed by       |  MB_STAT[n]   -- mailbox valid bit        |
           |  SV modules)       |  EXIT_CODE    -- C writes to end sim      |
           v                    |  SV_ERR_COUNT -- read by C at shutdown    |
+------------------------------++------------------------------------------+
|  SV modules  (all watch       |  pi_tb_pkg::sv_err_count                  |
|  physical bus wires)          |  (package-level variable, visible to      |
|                               |  all SV modules without hierarchical refs)|
|  pi_ahb_checker.sv    [AHB]   |                                           |
|  pi_apb_checker.sv    [APB]   |  Every $error call in every checker and   |
|  pi_axi4_checker.sv   [AXI4]  |  WCK monitor also does:                   |
|  pi_axi4s_checker.sv  [AXI4S] |    pi_tb_pkg::sv_err_count++              |
|  pi_ace_checker.sv    [ACE]   |                                           |
|                               |  pi_comm_slave reads sv_err_count to      |
|  pi_wck_mon_ahb.sv    [WCK]   |  serve the SV_ERR_COUNT APB register.     |
|  pi_wck_mon_apb.sv    [WCK]   |  C reads PI_COMM_SVERR at shutdown and    |
|  pi_wck_mon_axi4.sv   [WCK]   |  merges SV errors into the exit code.     |
+-------------------------------+-------------------------------------------+
```

### Key design properties

| Property | Implementation |
|---|---|
| Vendor independence | No DPI-C, no PLI/VPI  --  only standard SV and C99 |
| X/Z detection | `$isunknown()` in SV WCK monitors on physical bus wires |
| C<->SV communication | Volatile reads/writes to `pi_comm_slave.sv` at `PI_COMM_BASE` |
| Error accounting | `pi_tb_pkg::sv_err_count`  --  package variable incremented by all checkers |
| Simulation end | C writes to `PI_COMM_EXIT`; `pi_comm_slave` calls `$finish` |

---

## 3. Installation

### 3.1 Prerequisites

| Tool | Minimum version | Notes |
|---|---|---|
| C compiler | C99 | `<stdint.h>`, `<inttypes.h>` required |
| SV simulator | IEEE 1800-2012 | `$isunknown()`, `assert property`, packages |
| Any bus | Any | Communication slave is APB; DUT bus is any supported protocol |

### 3.2 Directory layout

```
c_api/
+-- c/                           <- C headers (never edit these)
|   +-- pi_capi.h                <- single master include for all C code
|   +-- pi_comm_map.h            <- communication slave address constants
|   +-- pi_types.h
|   +-- pi_util_internal.h
|   +-- pi_msg.h
|   +-- pi_reg_core.h
|   +-- pi_comm.h
|   +-- pi_pragma.h              <- pragma & cast macros (REG, OFFSET, ...)
|   +-- pi_delay.h               <- timing delay macros
|   +-- pi_rand.h                <- random-number macros
|   +-- pi_ahb.h  pi_apb.h  pi_axi.h
|   +-- pi_axi4.h  pi_axi4s.h  pi_ace.h
|   +-- pi_isr.h
|
+-- sv/                          <- SV modules (never edit these)
|   +-- pi_tb_pkg.sv             <- shared types + sv_err_count
|   +-- pi_tb_top.sv             <- wraps pi_comm_slave, exposes SV tasks
|   +-- pi_comm_slave.sv         <- APB communication slave
|   +-- pi_ahb_checker.sv
|   +-- pi_apb_checker.sv
|   +-- pi_axi4_checker.sv
|   +-- pi_axi4s_checker.sv
|   +-- pi_ace_checker.sv
|   +-- pi_clkrst_checker.sv     <- generic clock + reset checker (all buses)
|   +-- pi_wck_mon_ahb.sv
|   +-- pi_wck_mon_apb.sv
|   +-- pi_wck_mon_axi4.sv
|   +-- pi_ahb_if.sv .. pi_ace_if.sv   <- interface bundles (one per bus)
|   +-- pi_ahb_conn.sv .. pi_ace_conn.sv <- connection bundles (checker+WCK+clkrst)
|
+-- ip_specific/                 <- YOU edit these for your DUT
    +-- pi_comm_cfg.h            <- PI_COMM_BASE + channel indices (C)
    +-- pi_comm_cfg_pkg.sv       <- PI_COMM_BASE + channel indices (SV)
    +-- pi_bus_includes.svh      <- conditional bus selection (one include)
    +-- ip_example_conns.sv      <- AHB + APB instantiation template (+ comm slave)
    +-- ip_example_axi4s_conns.sv<- AXI4-Stream per-bus example template
    +-- ip_example_ace_conns.sv  <- ACE per-bus example template
```

Project-specific connection files (one real DUT each) live **outside** the kit
under `custom/<ip>/`, each with its own README — keeping the reusable API clean.
They consume the kit via `pi_bus_includes.svh`.

### 3.3 C compilation

Add the `c/` directory to your include path. No special flags required:

```makefile
CFLAGS += -I$(CAPI_ROOT)/c -std=c99
```

In **exactly one** `.c` file, define `PI_CAPI_IMPLEMENTATION` before the includes.
Always include `pi_comm_cfg.h` **before** `pi_capi.h` so that `PI_COMM_BASE` and
channel names are defined before the kit uses them:

```c
/* main.c  --  only here */
#define PI_CAPI_IMPLEMENTATION
#include "ip_specific/pi_comm_cfg.h"   /* sets PI_COMM_BASE, channel names */
#include "pi_capi.h"                   /* uses PI_COMM_BASE via #ifndef     */
```

All other `.c` files use the same include order:

```c
#include "ip_specific/pi_comm_cfg.h"
#include "pi_capi.h"
```

There is no `PI_SIM_MODE` flag and no DPI linking step. The same binary runs in simulation and on real hardware.

### 3.4 SV compilation

**Recommended:** use `pi_bus_includes.svh` in your connection file. Define only
the buses you need and include that one file — it pulls in all required modules.

```makefile
SV_SRCS = \
    $(CAPI_ROOT)/sv/pi_tb_pkg.sv         \
    $(CAPI_ROOT)/sv/pi_tb_top.sv         \
    $(CAPI_ROOT)/sv/pi_comm_slave.sv     \
    $(CAPI_ROOT)/sv/pi_ahb_checker.sv    \
    $(CAPI_ROOT)/sv/pi_apb_checker.sv    \
    $(CAPI_ROOT)/sv/pi_axi4_checker.sv   \
    $(CAPI_ROOT)/sv/pi_axi4s_checker.sv  \
    $(CAPI_ROOT)/sv/pi_ace_checker.sv    \
    $(CAPI_ROOT)/sv/pi_clkrst_checker.sv \
    $(CAPI_ROOT)/sv/pi_wck_mon_ahb.sv    \
    $(CAPI_ROOT)/sv/pi_wck_mon_apb.sv    \
    $(CAPI_ROOT)/sv/pi_wck_mon_axi4.sv   \
    $(CAPI_ROOT)/sv/pi_ahb_if.sv         \
    $(CAPI_ROOT)/sv/pi_apb_if.sv         \
    $(CAPI_ROOT)/sv/pi_axi4_if.sv        \
    $(CAPI_ROOT)/sv/pi_axi4s_if.sv       \
    $(CAPI_ROOT)/sv/pi_ace_if.sv         \
    $(CAPI_ROOT)/sv/pi_ahb_conn.sv       \
    $(CAPI_ROOT)/sv/pi_apb_conn.sv       \
    $(CAPI_ROOT)/sv/pi_axi4_conn.sv      \
    $(CAPI_ROOT)/sv/pi_axi4s_conn.sv     \
    $(CAPI_ROOT)/sv/pi_ace_conn.sv       \
    ip_specific/pi_bus_includes.svh      \
    ip_specific/ip_my_dut_conns.sv

# VCS
vcs -sverilog $(SV_SRCS) -o simv

# Xcelium
xrun -sv $(SV_SRCS)

# Questa
vlog -sv $(SV_SRCS)
```

No `-sv_lib` flag, no shared library linking. The communication slave is pure synthesisable SV.

**Gate-level runs:** add `+define+DISABLE_INTERFACE_CHECK` (VCS) /
`-define DISABLE_INTERFACE_CHECK` (Xcelium/Questa) to compile out every
protocol checker, WCK monitor, clock/reset checker, interface, and connection
module in one switch — see §22.7. The communication slave still compiles, so
the same C stimulus runs against the synthesized netlist.

### 3.5 Address map configuration

The communication slave occupies a 6 KB window starting at `PI_COMM_BASE`. The default is `0xFFFF_0000`. Override at compile time if your address map requires it:

```makefile
CFLAGS += -DPI_COMM_BASE=0xE000_0000u
```

**COMM_BASE auto-defaults** from `pi_comm_cfg_pkg::PI_COMM_BASE` in all WCK
monitors and connection modules.  You do not need to pass it per-instance.
See [Section 25.6](#256-unified-comm_base--set-once-propagate-everywhere).

### 3.6 Create your IP-specific connection file

```bash
cp ip_specific/ip_example_conns.sv ip_specific/ip_my_dut_conns.sv
```

**Three-step setup:**

**1. Pick your buses** — Uncomment the `PI_USE_*` defines at the top:

```systemverilog
`define PI_USE_AHB   1    // we have AHB slaves
`define PI_USE_APB   1    // we have APB slaves
//`define PI_USE_AXI4  1   // no AXI4 (commented = not compiled)
```

**2. Include one file** — pulls in only the buses you selected:

```systemverilog
`include "pi_bus_includes.svh"
```

**3. Wire each instance** — one interface + `pi_<bus>_conn` per bus port:

```systemverilog
pi_ahb_if #(.HSIZE_BITS(32)) ahb0_if (.HCLK(clk), .HRESETn(rstn));
assign ahb0_if.HADDR = dut.cfg_haddr;  // ... wire all signals ...
pi_ahb_conn #(.BUS_INSTANCE("AHB_CFG")) u_ahb0 (.if(ahb0_if));
```

**Multiple instances** — repeat with a different `BUS_INSTANCE` label.
**Zero instances** — leave the `PI_USE_*` define commented; no dead code.

See [Section 22](#22-ip-specific-connection-file) for the full reference.

---

## 4. C-Side Quick Start

```c
/* main.c */
#define PI_CAPI_IMPLEMENTATION
#include "ip_specific/pi_comm_cfg.h"  /* PI_COMM_BASE + channel names  --  edit this */
#include "pi_capi.h"                  /* uses PI_COMM_BASE from pi_comm_cfg.h     */
#include "my_regs.h"      /* #define UART_CR (*(vuint32_t*)0x40001000u) etc. */

int main(void) {
    PI_CAPI_STARTUP();

    PI_INFO("uart_test", "=== UART Loopback Test ===");

    /* Write baud-rate divisor, verify it was stored.
       SV WCK monitor checks PRDATA for X/Z on the APB bus wire. */
    PI_APB_WCK32(UART_BRD, 0x000000A0u);

    /* Read-modify-write: set TX+RX enable bits without touching others */
    PI_APB_BSET32(UART_CR, 0x00000003u);

    /* Verify the bits were set (only check bits [1:0]) */
    PI_APB_REM32(UART_CR, 0x00000003u, 0x00000003u);

    /* Poll for TX ready (max 100 reads before timeout error) */
    PI_APB_WAIT_REM32(UART_STATUS, 0x00000001u, 0x00000001u, 100u);

    PI_INFO("uart_test", "UART ready");

    /* Signal the SV testbench that configuration is done */
    PI_FLAG_SET(0);

    /* Wait for the SV testbench to confirm receive data is ready */
    PI_FLAG_WAIT(1, 1u);

    PI_CAPI_SHUTDOWN(0);
}
```

---

## 5. Type Definitions

All types are in `pi_types.h`, available through `pi_capi.h`.

### Volatile register types

```c
vint8_t   vint16_t   vint32_t   vint64_t    /* signed volatile   */
vuint8_t  vuint16_t  vuint32_t  vuint64_t   /* unsigned volatile */
```

### Register address declaration

```c
#define UART_CR     (*(vuint32_t*)0x40001000u)
#define UART_STATUS (*(vuint32_t*)0x40001004u)
#define UART_BRD    (*(vuint32_t*)0x40001008u)

/* Or via extern for addresses defined by a linker script */
extern vuint32_t UART_CR;
```

### Communication handle types

```c
pi_flag_t      /* uint16_t  --  flag index    0..65535 */
pi_trigger_t   /* uint16_t  --  trigger index           */
pi_mailbox_t   /* uint16_t  --  mailbox index           */
```

### General-purpose types

```c
str_t          /* const char*     --  string / message argument       */
addr_t         /* uintptr_t       --  address (alias for pi_addr_t)   */
uint_t         /* unsigned int    --  machine-width unsigned counter  */
int_t          /* signed int      --  machine-width signed counter    */
pi_comm_t      /* uint32_t        --  communication resource index    */
pi_time_t      /* int32_t         --  delay / timestamp value         */
```

### Volatile machine-width types

```c
vuint_t        /* volatile unsigned int  --  shared-state counters */
vint_t         /* volatile signed int    --  shared-state counters */
```

### Floating-point types

```c
float32_t      /* float            --  IEEE 754 binary32           */
float64_t      /* double           --  IEEE 754 binary64           */
vfloat32_t     /* volatile  float  --  volatile float register     */
vfloat64_t     /* volatile double  --  volatile double register    */
```

### Placeholder types (forward compatibility)

```c
float16_t      /* uint16_t   --  half-precision float           */
fract8_t       /*  int8_t    --  signed short _Fract (8 bits)   */
fract16_t      /* int16_t    --  signed _Fract      (16 bits)   */
fract24_t      /* int32_t    --  signed long _Fract (24 bits)   */
accum16_t      /* int16_t    --  signed short _Accum (16 bits)  */
accum24_t      /* int32_t    --  signed _Accum       (24 bits)  */
accum32_t      /* int32_t    --  signed long _Accum  (32 bits)  */
```

---

## 6. Naming Convention

```
PI_<BUS>_<OPERATION><WIDTH>
```

| Field | Values |
|---|---|
| `BUS` | `AHB` `APB` `AXI` `AXI4` `AXI4S` `ACE` |
| `OPERATION` | See table below |
| `WIDTH` | `8` `16` `32` `64` |

### Operation codes

| Code | Meaning |
|---|---|
| `R` | Read into variable |
| `RE` | Read + compare exact |
| `REM` | Read + compare + mask |
| `RRE` | Read into variable + compare |
| `RREM` | Read into variable + compare + mask |
| `RELU` | Read + unsigned range check |
| `RELS` | Read + signed range check |
| `W` | Write |
| `WR` | Write + readback compare (C-side) |
| `WRM` | Write + readback compare + mask (C-side) |
| `WRE` | Write + readback vs separate expected (C-side) |
| `WREM` | Write + readback + expected + mask (C-side) |
| `WCK` | Write + readback, all bits checked **in SV** (X/Z safe) |
| `WCKM` | Write + readback, masked bits checked **in SV** (X/Z safe) |
| `RMW` | Read-modify-write |
| `RMWR` | Read-modify-write + readback verify |
| `WAIT_RE` | Poll until exact match |
| `WAIT_REM` | Poll until masked match |
| `BSET` | Read-set bits-write |
| `BCLR` | Read-clear bits-write |
| `BINV` | Read-invert bits-write |
| `RERR` | Read expecting bus error response |
| `WERR` | Write expecting bus error response |
| `REI` | Read + compare + mask (alias for REM) |
| `WRI` | Write + readback + mask (alias for WRM) |
| `WREI` | Write + readback + expected + mask (alias for WREM) |
| `WRMR` | Write + readback + verify non-writable bits retained |
| `RMWRE` | Read-modify-write + readback vs expected |
| `BAND` | Read-AND-write (retain only masked bits) |
| `POLL` | Infinite poll until exact match |
| `POLLI` | Infinite poll until masked match |

---

## 7. Read Macros

### `PI_<BUS>_R<N>(address, destvar)`

Read `N` bits, store in `destvar`. No comparison.

```c
uint32_t status;
PI_AHB_R32(DMA_STATUS, status);
if (status & DMA_ERROR_BIT)
    PI_ERROR("dma_test", "DMA error flag set");
```

---

### `PI_<BUS>_RE<N>(address, expect_data)`

Read and compare exactly. Error if actual != expected.

```c
PI_APB_RE32(UART_CR, 0x00000000u);   /* verify reset state */
```

---

### `PI_<BUS>_REM<N>(address, expect_data, mask)`

Read, apply mask to both actual and expected, compare.

```c
/* Verify bits [1:0] == 0b01, ignore bits [31:2] */
PI_APB_REM32(UART_SR, 0x00000001u, 0x00000003u);
```

---

### `PI_<BUS>_RRE<N>(address, destvar, expect_data)`

Single read: stores in `destvar` AND compares against `expect_data`.

```c
uint32_t count;
PI_AHB_RRE32(ETH_TX_COUNT, count, 16u);
/* count is available for further use */
```

---

### `PI_<BUS>_RREM<N>(address, destvar, expect_data, mask)`

Single read: stores full value in `destvar`, masked comparison against `expect_data`.

```c
uint32_t cfg;
PI_AXI4_RREM32(DMA_CFG, cfg, 0x000000A0u, 0x000000F0u);
```

---

## 8. Write Macros

### `PI_<BUS>_W<N>(address, write_data)`

Write. No readback.

```c
PI_AXI4_W32(DMA_SRC_ADDR, 0x20000000u);
PI_AXI4_W32(DMA_COUNT,    0x00000100u);
PI_AXI4_W32(DMA_CTRL,     0x00000001u);   /* GO */
```

---

### `PI_<BUS>_WR<N>(address, write_data)`

Write then read back; compare readback with write_data (C-side, full mask). Use `WCK` instead when X/Z detection matters.

```c
PI_APB_WR32(UART_BRD, 0x000001A4u);
```

---

### `PI_<BUS>_WRM<N>(address, write_data, mask)` / `PI_<BUS>_WRE<N>` / `PI_<BUS>_WREM<N>`

Variants of WR with mask, separate expected value, or both. All comparisons run C-side. See [Section 9](#9-write-and-check-macros-wck--wckm) for SV-side verification.

---

## 9. Write-and-Check Macros (WCK / WCKM)

> **Use WCK/WCKM instead of WR/WRM for all critical register writes in simulation.**
> The comparison runs in SystemVerilog where `$isunknown()` detects X/Z.
> A C-side comparison will silently evaluate against garbage if the RTL drives X on the data bus.

### `PI_<BUS>_WCK<N>(address, write_data)`

**What C does:**
1. Issues the write bus transaction (volatile store)
2. Issues the read bus transaction  --  **the return value is discarded**

**What the SV WCK monitor does** (self-contained, no communication from C needed):
1. Latches the written address and data from the write bus transaction
2. Captures the data bus wire (`HRDATA`/`PRDATA`/`RDATA`) on the read transaction
3. Calls `$isunknown()`  --  detects uninitialised register flip-flops or missing mux defaults
4. Performs the comparison against the latched write data
5. On failure: fires `$error` in the simulator log AND increments `pi_tb_pkg::sv_err_count`

```c
/* Write UART baud-rate divisor.
   SV monitor catches X/Z that the C BFM would collapse silently. */
PI_APB_WCK32(UART_BRD, 0x000000A0u);

/* AHB config register write */
PI_AHB_WCK32(DMA_CFG, 0x00000005u);
```

---

### `PI_<BUS>_WCKM<N>(address, write_data, mask)`

Same as WCK but only verifies the bits selected by `mask` in SV. Use when some bits of the register are read-only, W1C, or hardware-driven.

```c
/* UART_CR layout:
     bits [31:2]  RO  --  hardware status
     bits  [1:0]  RW  --  TX enable [1], RX enable [0]
   Write 0x03, verify only bits [1:0] in SV */
PI_APB_WCKM32(UART_CR, 0x00000003u, 0x00000003u);
```

---

## 10. Read-Modify-Write Macros

### `PI_<BUS>_RMW<N>(address, write_data, mask)`

Read current value; replace bits where `mask=1` with `write_data`; write back.

```c
/* Set prescaler field [7:4] = 0b0101 without disturbing other bits */
PI_AHB_RMW32(TIMER_CFG, 0x00000050u, 0x000000F0u);
```

---

### `PI_<BUS>_RMWR<N>(address, write_data, mask)`

RMW followed by readback that verifies the modified field (C-side).

```c
PI_AXI4_RMWR32(DMA_PRI_REG, 0x00000020u, 0x00000030u);
```

---

## 11. Polling Macros

### `PI_<BUS>_WAIT_RE<N>(address, expect_data, read_attempts)`

Poll until `actual == expect_data`, or timeout after `read_attempts` reads.
`read_attempts=0` polls indefinitely (use a SV watchdog timer in that case).

```c
/* Wait up to 1000 reads for DMA done bit */
PI_AHB_WAIT_RE32(DMA_STATUS, 0x00000001u, 1000u);

/* Wait indefinitely for PLL lock */
PI_APB_WAIT_RE32(PLL_STATUS, 0x00000001u, 0u);
```

---

### `PI_<BUS>_WAIT_REM<N>(address, expect_data, mask, read_attempts)`

Poll until `(actual & mask) == (expect_data & mask)`.

```c
/* Wait for bits [2:0] of IRQ_STATUS to be 0b111 */
PI_APB_WAIT_REM32(IRQ_STATUS, 0x00000007u, 0x00000007u, 500u);
```

---

## 12. Bit-Operation Macros

All three are Read-Modify-Write. The `mask` selects which bits to operate on.

### `PI_<BUS>_BSET<N>(address, mask)`  --  set bits

```c
/* Set TX-enable [1] and RX-enable [0] */
PI_APB_BSET32(UART_CR, 0x00000003u);
```

### `PI_<BUS>_BCLR<N>(address, mask)`  --  clear bits

```c
PI_AHB_BCLR32(DMA_CTRL, 0x00000008u);   /* clear IRQ-enable bit [3] */
```

### `PI_<BUS>_BINV<N>(address, mask)`  --  invert bits

```c
PI_APB_BINV32(UART_CR, 0x00000080u);    /* toggle loopback bit [7] */
```

### `PI_<BUS>_BAND<N>(address, mask)`  --  bitwise AND

Retains only the bits selected by `mask`, clears all others.  Read-Modify-Write.

```c
PI_AHB_BAND32(DMA_CTRL, 0x0000000Fu);   /* keep only bits [3:0], clear rest */
```

---

## 13. Range-Check Macros

### `PI_<BUS>_RELU<N>(address, lo, hi)`  --  unsigned range

```c
/* Verify ADC reading is between 0x0200 and 0x0800 */
PI_APB_RELU32(ADC_RESULT, 0x00000200u, 0x00000800u);
```

### `PI_<BUS>_RELS<N>(address, lo, hi)`  --  signed range

```c
/* Verify signed temperature sensor: -40 to +125 degC */
PI_APB_RELS16(TEMP_REG, (int16_t)-40, (int16_t)125);
```

---

## 14. Error-Response Macros

These verify that the bus slave correctly signals an error response. The C macro performs the access; the SV protocol checker on the bus wire verifies the response signal (`HRESP`/`PSLVERR`/`BRESP`/`RRESP`).

### `PI_<BUS>_RERR<N>(address)`  --  read expecting error

### `PI_<BUS>_WERR<N>(address, write_data)`  --  write expecting error

```c
/* Verify that writing to a protected register triggers HRESP=ERROR */
PI_INSTALL_ISR(BUSFAULT_VEC, busfault_isr);
PI_AHB_WERR32(SECURE_REG, 0xDEADBEEFu);
PI_UNINSTALL_ISR(BUSFAULT_VEC);

/* Verify PSLVERR on unmapped APB address */
PI_APB_RERR32(UNMAPPED_ADDR);
```

---

## 15. Messaging Macros

Six severity levels. All output goes to `stderr`. The SV testbench log is a separate stream, correlated by simulation timestamp.

| Macro | Level | Purpose |
|---|---|---|
| `PI_DEBUG(src, msg)` | DEBUG | Low-level detail  --  hidden by default |
| `PI_TRACE(src, msg)` | TRACE | Function entry/exit, state transitions |
| `PI_INFO(src, msg)` | INFO | Test phase labels, checkpoints |
| `PI_WARN(src, msg)` | WARN | Suspicious but non-fatal condition |
| `PI_ERROR(src, msg)` | ERROR | Definite fault  --  increments error count |
| `PI_FATAL(src, msg)` | FATAL | Writes exit code, calls `exit()` |

```c
PI_INFO("dma_test", "Starting 1024-byte DMA transfer");
PI_DEBUG("dma_test", "Source address register written");
PI_WARN("dma_test", "FIFO nearly full  --  bandwidth may be reduced");
PI_ERROR("dma_test", "Packet count mismatch after transfer");
PI_FATAL("dma_test", "Null pointer in DMA descriptor  --  aborting");
```

### Value display macros

```c
uint32_t freq;
PI_AHB_R32(CLK_MEAS, freq);
PI_SHOW32("clk_test", "Measured frequency (Hz)", freq);
/* -> [PI TRACE][clk_test] Measured frequency (Hz) = 0x017D7840 */
```

Available: `PI_SHOW8`, `PI_SHOW16`, `PI_SHOW32`, `PI_SHOW64`, `PI_SHOWA`.

### ID-prefixed messaging

Separate the source identifier from the message text:

```c
PI_ID_INFO ("dma_test", "Transfer complete");
PI_ID_ERROR("dma_test", "CRC mismatch in packet 3");
```

Available: `PI_ID_DEBUG`, `PI_ID_TRACE`, `PI_ID_INFO`, `PI_ID_WARN`, `PI_ID_ERROR`, `PI_ID_FATAL`.

### Value-appending messaging

Append a formatted value to the message.  Available at all 6 severity levels for widths 8, 16, 32, 64:

```c
PI_INFO32("DMA source address set to", src_addr);
PI_ERROR8("Unexpected status byte", status);
```

Available: `PI_DEBUG8..64`, `PI_TRACE8..64`, `PI_INFO8..64`, `PI_WARN8..64`, `PI_ERROR8..64`, `PI_FATAL8..64`.

### Address and string variants

```c
PI_INFOADDR("Register base address at", base_addr);
PI_INFOSTR("Configuration", "UART loopback mode enabled");
```

Available: `PI_DEBUGADDR..PI_FATALADDR`, `PI_DEBUGSTR..PI_FATALSTR`.
And ID-combined: `PI_ID_INFO8` .. `PI_ID_FATAL64`, `PI_ID_INFOADDR`..`PI_ID_FATALADDR`, `PI_ID_INFOSTR`..`PI_ID_FATALSTR`.

See [Section 35](#35-messaging-reference--all-variants) for the complete reference.

---

## 16. Testbench Communication

All communication between C and the SV testbench uses **volatile reads and writes to the communication slave** at `PI_COMM_BASE`. There is no DPI-C.

### Why memory-mapped instead of DPI-C

DPI-C blocking tasks are not portable across VCS, Questa, and Xcelium due to differences in how the simulator's event scheduler handles suspended C threads waiting on SV task completion. The memory-mapped approach uses only standard bus transactions  --  it is portable to any simulator, to FPGA emulation, and to hardware testers.

### Flags  --  sticky single-bit signals

| Macro | Blocking? | Protocol |
|---|---|---|
| `PI_FLAG_SET(n)` | No | Write 1 to `FLAG[n]` |
| `PI_FLAG_CLEAR(n)` | No | Write 0 to `FLAG[n]` |
| `PI_FLAG_CHECK(n, var)` | No | Read `FLAG[n]` into `var` |
| `PI_FLAG_WAIT(n, state)` | Yes (C polls) | Read `FLAG[n]` in loop until == `state` |

```c
/* C signals configuration complete to the SV testbench */
#define CFG_DONE_FLAG  0u
PI_FLAG_SET(CFG_DONE_FLAG);

/* C waits for the SV testbench to signal data is ready */
#define TB_DATA_READY_FLAG  1u
PI_FLAG_WAIT(TB_DATA_READY_FLAG, 1u);
```

```systemverilog
// SV testbench side  --  hierarchical task on pi_tb_top
u_pi_tb.pi_tb_set_flag(CFG_DONE_FLAG);     // signal done to C
u_pi_tb.pi_tb_wait_flag(TB_DATA_READY_FLAG, 1'b1);  // wait for C
```

> **Direction:** define separate flag indices for each direction. Do not have both C and SV set the same flag index.

---

### Triggers  --  point-in-time events

| Macro | Blocking? | Protocol |
|---|---|---|
| `PI_TRIGGER_SET(n)` | No | Write 1 to `TRIGGER[n]` |
| `PI_TRIGGER_GET(n)` | Yes (C polls, then clears) | Read until non-zero, write 0 |

```c
/* Handshake: C signals ready; SV sends data; repeat */
uint8_t data[64];
uint8_t beats;
PI_MB_GET8(DATA_MB, beats);             /* blocking: wait for beat count */
PI_TRIGGER_SET(C_READY_TRIGGER);        /* tell SV: ready for beat 0 */
for (uint8_t i = 0; i < beats; i++) {
    PI_MB_GET8(DATA_MB, data[i]);
    PI_TRIGGER_SET(C_READY_TRIGGER);    /* ready for next beat */
}
```

---

### Mailboxes  --  data with timing

| Macro | Blocking? | Protocol |
|---|---|---|
| `PI_MB_PUT8/16/32/64(n, data)` | No | Write data then set `MB_STAT[n]` valid |
| `PI_MB_GET8/16/32/64(n, &var)` | Yes (C polls) | Poll `MB_STAT[n]`, read data, clear stat |

```c
/* C sends an expected CRC value to the SV testbench for comparison */
uint32_t expected_crc = compute_crc(payload, len);
PI_MB_PUT32(TX_CRC_MB, expected_crc);

/* C receives a configuration parameter from the SV testbench */
uint32_t baud_rate;
PI_MB_GET32(CFG_PARAMS_MB, baud_rate);
PI_APB_WCK32(UART_BRD, baud_rate);
```

```systemverilog
// SV testbench side
logic [63:0] data;
u_pi_tb.pi_tb_put_mb(CFG_PARAMS_MB, 64'd115200);
u_pi_tb.pi_tb_get_mb(TX_CRC_MB, data);
```

> **Index ranges (recommended):**  Flags 0-255, Triggers 256-511, Mailboxes 512-767.
> Define all indices in a shared header included by both C and SV.

---

## 17. Interrupt Service Routine Macros

### `PI_ISR_INIT()`  --  call from crt0 before main()

Populates all vector slots with a default fatal handler. Any unhandled interrupt writes the exit code to `PI_COMM_EXIT` and calls `exit()`.

### `PI_INSTALL_ISR(vector_number, function)`

```c
static volatile uint32_t uart_rx_count = 0;

void uart_rx_isr(void) {
    uint8_t ch;
    PI_APB_R8(UART_RX_DATA, ch);
    rx_buf[uart_rx_count++] = ch;
}

int main(void) {
    PI_CAPI_STARTUP();
    PI_INSTALL_ISR(UART_RX_VEC, uart_rx_isr);
    PI_APB_BSET32(UART_CR, 0x00000004u);   /* enable RX interrupt */
    /* ... test ... */
    PI_UNINSTALL_ISR(UART_RX_VEC);
    PI_CAPI_SHUTDOWN(0);
}
```

### `PI_UNINSTALL_ISR(vector_number)`  --  restores fatal default handler

---

## 18. Error Tracking and Exit Codes

### Global state

| Accessor | Type | Description |
|---|---|---|
| `PI_ERROR_COUNT()` | `unsigned` | C-side errors since startup |
| `PI_FAIL_STATUS()` | `int` | 1 if the last macro detected a fault |
| `PI_MAX_ERRORS` | compile-time | Max errors before forced abort (default 15) |
| `PI_COMM_SVERR` | volatile reg read | SV-side error count (checkers + WCK monitors) |

### Exit code layout

| Exit code | Meaning |
|---|---|
| `0x00` | Test passed |
| `0x01`-`0x0F` | Test failed  --  N combined C+SV errors |
| `0x10` | Aborted: `PI_FATAL` called |
| `0x20`-`0x2F` | Aborted: error count limit reached |
| `0x30`-`0x3F` | Aborted: unexpected interrupt |

### Shutdown sequence

`PI_CAPI_SHUTDOWN(return_value)`:
1. Reads `PI_COMM_SVERR`  --  counts all `$error` calls from protocol checkers and WCK monitors
2. Combines C errors + SV errors + return value into final exit code
3. Writes to `PI_COMM_EXIT`  --  `pi_comm_slave` sees this and calls `$finish`

This means a single exit code captures **both** C-side stimulus errors and SV-side protocol violations.

---

## 19. SV Protocol Checkers

Five protocol checker modules plus one generic clock/reset checker run
continuously on the bus wires. Every assertion failure:
- Fires `$error` in the simulator log with a verbose message naming the bus instance
- Increments `pi_tb_pkg::sv_err_count`, which C reads at shutdown via `PI_COMM_SVERR`

### Check inventory by bus

| Bus | X/Z checks | Protocol checks |
|---|---|---|
| AHB | HTRANS, HSIZE, HWRITE, HREADY, HRESP, HADDR, HBURST, HPROT, HWDATA, HRDATA, HSEL | HTRANS/HBURST/HSIZE encoding, address alignment, SEQ/BUSY ordering, burst stability, wait-state limit, INCR_MAX, ERROR 2-cycle, HREADYOUT during reset, SPLIT guard, HGRANT one-hot, HMASTLOCK rules, HSEL lock stability, SINGLE burst rules, HREADY during IDLE |
| APB | PSEL, PENABLE, PWRITE, PREADY, PSLVERR, PRDATA, PADDR, PWDATA | Setup→access timing, PADDR/PWRITE/PWDATA stability, PENABLE deassert, PSLVERR timing, PSEL one-hot, PSEL glitch protection, PREADY deadlock timeout, PSEL+PENABLE simultaneous guard |
| AXI4 | All VALID/READY signals, AWADDR/AWSIZE/AWBURST, WDATA/WSTRB, BRESP, ARADDR, RDATA/RRESP | VALID stability, reset, WLAST alignment, burst encoding, deadlock (all 5 channels), 4KB boundary, AXCACHE encoding, exclusive access EXOKAY, WRAP burst lengths, AWLEN/ARLEN max, WSTRB sizing |
| AXI4-Stream | TVALID, TDATA, TLAST, TKEEP, TSTRB, TREADY | TVALID stability, reset, TSTRB⊂TKEEP, inter-packet gap, backpressure, TDATA stability, TKEEP contiguity, TID/TDEST/TUSER packet stability |
| ACE | ACVALID/ACSNOOP/ACADDR/ACPROT, CRVALID/CRRESP, CDDATA, ACREADY/CRREADY | Snoop handshake stability, CRRESP→CDVALID obligation, domain encoding, reserved ACSNOOP, barrier+snoop rules, AW/ARSNOOP encoding, domain coherence, CDVALID X/Z |

### Checker parameters

```systemverilog
pi_ahb_checker #(
  .BUS_INSTANCE ("AHB_UART_SLV"),   // shown in every $error message
  .VERIFY_SLAVE (1),
  .VERIFY_MASTER(0),
  .WAIT_MAX     (16),
  .HSIZE_BITS   (32),
  .CONFIG_XPROP (1)                  // always keep 1  --  X/Z is always an error
) u_ahb_uart_chk ( .* );
```

### Liveness properties — `PI_ENABLE_LIVENESS` fence

A few rules are inherently *liveness/eventuality* checks: "after X, Y must
**eventually** happen", expressed with an unbounded `##[1:$]` window. Unbounded
properties are expensive — each attempt spawns an evaluation thread that lives
until the consequent matches — so they are compiled **out by default** and sit
behind a single activation fence:

| Checker | Property | Rule |
|---|---|---|
| APB | `p_paddr_stable` | PADDR held from SETUP through to ACCESS |
| ACE | `p_cdvalid_after_data_transfer` | `CRRESP[0]` (DataTransfer) ⇒ CDVALID eventually |
| AXI4 | `p_csysack_follows_csysreq` (also under `CONFIG_LP`) | `$fell(CSYSREQ)` ⇒ `$fell(CSYSACK)` eventually |

To activate them, define the macro for the compilation unit:

```
# VCS / Xcelium / Questa
+define+PI_ENABLE_LIVENESS          # VCS
-define PI_ENABLE_LIVENESS          # Xcelium / Questa
```

The bounded per-cycle handshake and stability checks (the bulk of the
inventory above) always run — only these unbounded eventualities are gated.

### 19.1 Clock & reset checker (`pi_clkrst_checker`)

A protocol checker proves the *handshakes* on a bus are legal, but it assumes
the clock is running and the reset is well behaved. `pi_clkrst_checker` proves
those assumptions for a single clock + reset pair.

| Check | Meaning |
|---|---|
| `CLK_X` | clock is X/Z while the block is out of reset |
| `RST_X` | reset line is X/Z at any time |
| `CLK_STUCK` | clock stopped toggling out of reset (watchdog) — only when `CHECK_ACTIVITY=1` |
| `CLK_SLOW` | clock period longer than nominal + tolerance — only when `CLK_PERIOD_PS>0` |
| `CLK_GLITCH` | clock period shorter than nominal − tolerance (runt/glitch) — only when `CLK_PERIOD_PS>0` |
| `RST_WIDTH` | reset asserted for less than `MIN_RST_PS` |
| `RST_NEVER` | clock ran before any power-on reset — only when `EXPECT_POR=1` |

Key parameters: `INSTANCE` (label), `ACTIVE_LOW` (reset polarity, default 1),
`CHECK_ACTIVITY` (require the clock to keep toggling — set **0** for gated clock
branches that legally stop), `CLK_PERIOD_PS` (nominal period in ps; 0 disables
frequency/glitch checks), `PERIOD_TOL_PCT`, `MAX_IDLE_PS` (stuck-clock watchdog
window), `MIN_RST_PS`, `EXPECT_POR`.

**Automatic on every bus.** Each `pi_<bus>_conn` instantiates one
`pi_clkrst_checker` for its own bus clock/reset (gated by `CHECK_CLKRST`,
default 1). The conn forwards `CLK_CHECK_ACTIVITY`, `CLK_PERIOD_PS`,
`CLK_PERIOD_TOL_PCT`, `CLK_MAX_IDLE_PS`, and `RST_MIN_PS`:

```systemverilog
pi_apb_conn #(
  .BUS_INSTANCE       ("APB_REGS"),
  .CHECK_CLKRST       (1),     // 1 = also check PCLK/PRESETn (default)
  .CLK_CHECK_ACTIVITY (1),     // PCLK is free-running
  .CLK_PERIOD_PS      (10000)  // optional: 100 MHz -> police frequency/glitch
) u_apb (.if(apb_if));
```

**Standalone, for clocks with no bus** (processing clocks, pixel clocks, gated
clock branches). The checker is pulled in automatically by
`pi_bus_includes.svh`:

```systemverilog
pi_clkrst_checker #(
  .INSTANCE       ("PROC_CLK"),
  .CHECK_ACTIVITY (1)          // free-running root clock
) u_proc_clk (.CLK(dut.proc_clk), .RST_IN(dut.resetn));

// Gated branch — legally stops, so do not enforce activity:
pi_clkrst_checker #(
  .INSTANCE       ("AXI_GATED_CLK_0"),
  .CHECK_ACTIVITY (0)
) u_axi_clk0 (.CLK(dut.axi_clk[0]), .RST_IN(dut.resetn));
```

> Timescale note: delays use the `1ps` literal, so the compilation unit must
> have a timeprecision of 1ps or finer (the usual case).

---

## 20. WCK Architecture  --  Why SV Does the Comparison

### The X/Z problem in simulation

When RTL hardware drives X (undefined) on a data bus:

```
RTL HRDATA wire  ->  X  (four-state SV value)
                      v
  Bus Functional Model  collapses X  ->  0 or 1  (arbitrary)
                      v
  C volatile read  returns 0 or 1  (garbage  --  C cannot tell)
                      v
  C comparison:  (garbage == expected)  may return TRUE  <- silent false pass
```

This makes any C-side comparison unreliable for detecting uninitialised registers, missing mux defaults, or bus conflicts.

### The WCK solution  --  self-contained SV monitors

```
C:  volatile write  ->  AHB/APB/AXI4 write transaction on RTL bus
                                         v
              SV WCK monitor sees write -> latches (address, write_data)

C:  volatile read (C discards value)  ->  read transaction on RTL bus
                                         v
              SV WCK monitor sees read to same address
              -> captures HRDATA/PRDATA/RDATA from physical wire
              -> $isunknown(HRDATA)  <- TRUE catches X/Z that C could not
              -> comparison in SV against latched write_data
              -> $error if fail  +  pi_tb_pkg::sv_err_count++
```

No DPI-C, no arm/query handshake, no hierarchical reference between modules. The monitors are fully self-contained bus watchers.

### COMM_BASE exclusion

The WCK monitors exclude the `PI_COMM_BASE` address range from write tracking. This ensures that any flag, trigger, or mailbox access that happens between the WCK write and WCK read (e.g., logging a message) does not corrupt the write-address latch.

### Package variable  --  `pi_tb_pkg::sv_err_count`

All SV checker error macros and WCK monitor error paths increment this single package-level variable. No hierarchical references are needed  --  the variable is visible everywhere via `import pi_tb_pkg::*`. The communication slave reads it for the `SV_ERR_COUNT` APB register. C reads that register at `PI_COMM_SVERR` during shutdown.

---

## 21. Communication Slave  --  Address Map

The `pi_comm_slave.sv` module is an APB slave at `PI_COMM_BASE`. It owns a 6 KB window:

```
PI_COMM_BASE + 0x0000 + n*4   FLAG[n]         n = 0..255
PI_COMM_BASE + 0x0400 + n*4   TRIGGER[n]      n = 0..255
PI_COMM_BASE + 0x0800 + n*8   MB_DATA_LO[n]   n = 0..255  (bits 31:0)
PI_COMM_BASE + 0x0804 + n*8   MB_DATA_HI[n]   n = 0..255  (bits 63:32)
PI_COMM_BASE + 0x1000 + n*4   MB_STAT[n]      n = 0..255  bit[0]=valid
PI_COMM_BASE + 0x1400         EXIT_CODE        C writes -> SV calls $finish
PI_COMM_BASE + 0x1404         SV_ERR_COUNT     SV writes; C reads at shutdown
PI_COMM_BASE + 0x1500 + n*4   BARRIER_THRESH[n] n = 0..63  set threshold
PI_COMM_BASE + 0x1600 + n*4   BARRIER_ENTER[n]  n = 0..63  C writes 1 on arrival
PI_COMM_BASE + 0x1700 + n*4   BARRIER_RELEASE[n] n = 0..63  C polls for release
```

### Register semantics

**FLAG[n]**
- Write 1: set flag; Write 0: clear flag; Read: current value (sticky)

**TRIGGER[n]**
- Write 1: fire trigger (setter side)
- Read then write 0: detect and consume (getter side)

**MB_DATA_LO/HI[n] + MB_STAT[n]**
- Put: write data, then write 1 to STAT
- Get: poll STAT until bit[0]=1, read data, write 0 to STAT

**EXIT_CODE**
- C writes the final 8-bit exit code (zero-extended to 32 bits)
- `pi_comm_slave` detects the write, displays the simulation summary, and calls `$finish`

**SV_ERR_COUNT**
- Backed by `pi_tb_pkg::sv_err_count`
- Incremented by every protocol checker and WCK monitor via their `PI_*_ERR` macros
- C reads it at `PI_CAPI_SHUTDOWN` via `PI_COMM_SVERR`

**BARRIER_THRESH[n]**
- C writes the number of threads that must rendezvous at barrier n
- Writing 0 releases all waiters immediately.  Threshold persists until changed.

**BARRIER_ENTER[n]**
- C writes 1 to signal arrival at barrier n.  The SV slave increments an internal counter.  When count reaches threshold, BARRIER_RELEASE is set to 1 and count resets.

**BARRIER_RELEASE[n]**
- C polls this register; bit[0]=1 means the barrier has released.  The SV slave resets release to 0 after C reads it, ready for the next rendezvous.

---

## 22. IP-Specific Connection File

This is the **only file you write or edit** for each new IP-under-verification. The kit modules in `c/` and `sv/` are never modified.

### Mandatory connections

```systemverilog
// ip_specific/ip_my_dut_conns.sv

// 1. Select the bus protocols your design uses
`define PI_USE_AHB   1
`define PI_USE_APB   1

// 2. One include pulls in only the files for selected buses
`include "pi_bus_includes.svh"

// 3. Testbench communication slave  --  one instance required
pi_tb_top u_pi_tb (
  .PCLK    (tb.sys_clk),    .PRESETn (tb.sys_resetn),
  .PSEL    (tb.comm_psel),  .PENABLE (tb.comm_penable),
  .PADDR   (tb.comm_paddr), .PWRITE  (tb.comm_pwrite),
  .PWDATA  (tb.comm_pwdata),.PRDATA  (tb.comm_prdata),
  .PREADY  (tb.comm_pready),.PSLVERR (tb.comm_pslverr)
);

// 4. One interface + one conn module per DUT bus instance
pi_ahb_if #(.HSIZE_BITS(32)) ahb_if (.HCLK(dut.hclk), .HRESETn(dut.hrstn));
assign ahb_if.HADDR  = dut.haddr;   // ... wire all signals ...
assign ahb_if.HTRANS = dut.htrans;
// ...
pi_ahb_conn #(.BUS_INSTANCE("AHB_CFG"), .HSIZE_BITS(32))
    u_ahb (.if(ahb_if));
```

**COMM_BASE auto-defaults** from `pi_comm_cfg_pkg::PI_COMM_BASE` — you do NOT
need to pass it to individual monitors.  Set it once in `pi_comm_cfg_pkg.sv`.

### Adding a second instance of the same bus type

Repeat the interface + conn block with a different label.  The `BUS_INSTANCE`
string is the only distinguisher — both instances run independently.

```systemverilog
pi_ahb_if #(.HSIZE_BITS(32)) ahb2_if (.HCLK(dut.hclk2), .HRESETn(dut.hrstn2));
// ... wire signals to ahb2_if ...
pi_ahb_conn #(.BUS_INSTANCE("AHB_DATA"), .HSIZE_BITS(32))
    u_ahb2 (.if(ahb2_if));
```

### Buses with zero instances

Simply leave the `PI_USE_*` define commented for that bus type.  Nothing is
compiled, zero overhead.  See `ip_specific/pi_bus_includes.svh`.

---

### 22.6 Connection Setup — Pick-and-Choose by Bus Type

**Your design may have 2 AHBs and 1 APB but no AXI4, no AXI4S, no ACE.**
The API adapts to exactly what you have:

```systemverilog
// Define ONLY the buses your design actually uses
`define PI_USE_AHB   1
`define PI_USE_APB   1
// AXI4, AXI4S, ACE: not defined → not compiled → zero overhead

`include "pi_bus_includes.svh"  // one line, pulls in only what you need
```

Each bus instance needs **one interface + one `pi_<bus>_conn` module**.
Multiple instances repeat the same pattern with a different label.

#### Interface-based pattern (recommended)

Define one SV `interface` per bus, wire your DUT signals to the interface
**once**, then pass the interface to a single `pi_<bus>_conn` module that
bundles both the protocol checker and WCK monitor:

```systemverilog
// 1. Instantiate the interface
pi_ahb_if #(.HSIZE_BITS(32)) ahb_cfg_if (.HCLK(dut.hclk), .HRESETn(dut.hresetn));

// 2. Connect DUT signals to the interface (do this ONCE)
assign ahb_cfg_if.HADDR  = dut.cfg_haddr;
assign ahb_cfg_if.HTRANS = dut.cfg_htrans;
assign ahb_cfg_if.HWRITE = dut.cfg_hwrite;
// ... remaining AHB signals ...

// 3. One line for checker + WCK monitor (COMM_BASE auto-defaults)
pi_ahb_conn #(.BUS_INSTANCE("AHB_CFG"), .HSIZE_BITS(32))
    u_ahb_cfg (.if(ahb_cfg_if));
```

**Benefits of Pattern A:**
- One connection point per bus — signals wired once, shared by checker + monitor
- Fewer lines of code (~50% reduction vs port-based)
- Parameter derivation from interface eliminates width mismatches
- Easier to add/remove bus interfaces during IP bring-up

#### Port-based access (for custom/legacy configurations)

The individual checker and monitor modules are always available for direct
instantiation when you need full control.  See `ip_example_conns.sv` for
commented examples.

**Files provided per bus:**

| Bus | Interface | Connection Module | Checker | WCK Monitor |
|---|---|---|---|---|
| AHB | `pi_ahb_if.sv` | `pi_ahb_conn.sv` | `pi_ahb_checker.sv` | `pi_wck_mon_ahb.sv` |
| APB | `pi_apb_if.sv` | `pi_apb_conn.sv` | `pi_apb_checker.sv` | `pi_wck_mon_apb.sv` |
| AXI4 | `pi_axi4_if.sv` | `pi_axi4_conn.sv` | `pi_axi4_checker.sv` | `pi_wck_mon_axi4.sv` |
| AXI4-Stream | `pi_axi4s_if.sv` | `pi_axi4s_conn.sv` | `pi_axi4s_checker.sv` | — (no WCK) |
| ACE | `pi_ace_if.sv` | `pi_ace_conn.sv` | `pi_ace_checker.sv` | — (use AXI4 WCK) |
| (all buses) | — | (built into each conn) | `pi_clkrst_checker.sv` | — |

Every `pi_<bus>_conn` instantiates a `pi_clkrst_checker` for its bus clock
automatically (see §19.1). `pi_clkrst_checker.sv` is always included by
`pi_bus_includes.svh`, so you can also instantiate it standalone for clocks
that carry no bus.

**Conditional include file:** `ip_specific/pi_bus_includes.svh`
Define `PI_USE_AHB/APB/AXI4/AXI4S/ACE` before including — only selected
buses are compiled.  COMM_BASE auto-defaults from `pi_comm_cfg_pkg`.

> Project-specific (custom) connection files live **outside** the kit, e.g.
> under `custom/<ip>/`, so the reusable API stays clean. They consume the kit
> exactly as above via `pi_bus_includes.svh`.

---

### 22.7 Gate-level — `DISABLE_INTERFACE_CHECK`

Every protocol checker, WCK monitor, clock/reset checker, interface bundle and
`pi_<bus>_conn` attaches to the DUT's **interface signals**. After synthesis,
those internal signals are flattened, renamed, or optimised away, so the
hierarchical connections become void and would fail to bind in a gate-level
netlist.

Define **`DISABLE_INTERFACE_CHECK`** to compile out all of that machinery in a
single switch:

```
+define+DISABLE_INTERFACE_CHECK     # VCS
-define DISABLE_INTERFACE_CHECK      # Xcelium / Questa
```

What stays / what goes when it is defined:

| Component | RTL run | Gate-level (`DISABLE_INTERFACE_CHECK`) |
|---|---|---|
| Communication slave (`pi_tb_top` / `pi_comm_slave`) | ✅ compiled | ✅ compiled — it wires to testbench signals, not DUT internals |
| Protocol checkers, WCK monitors, clkrst checkers | ✅ | ❌ compiled out |
| Bus interfaces + `pi_<bus>_conn` modules | ✅ | ❌ compiled out |

This works because:
- `pi_bus_includes.svh` wraps every checker/interface/conn `include` (and
  `pi_clkrst_checker`) under `` `ifndef DISABLE_INTERFACE_CHECK ``, while the
  communication-slave includes stay unconditional.
- Each connection file (`ip_example_conns.sv`, and your own `ip_*_conns.sv`)
  fences its interface + `conn` instantiations under the same macro, leaving the
  `pi_tb_top` instance outside the fence.

The same C stimulus binary therefore runs unchanged against the gate-level DUT —
you simply lose interface checking, which is expected post-synthesis.

> When you write a new connection file, keep the `pi_tb_top` instance **outside**
> the `` `ifndef DISABLE_INTERFACE_CHECK `` fence and put every interface +
> `conn` (and any standalone `pi_clkrst_checker`) **inside** it.

---

## 23. Complete Example Test

### Register definitions

```c
/* uart_regs.h */
#define UART_CR      (*(vuint32_t*)0x40001000u)
#define UART_SR      (*(vuint32_t*)0x40001004u)
#define UART_BRD     (*(vuint32_t*)0x40001008u)
#define UART_TXDATA  (*(vuint32_t*)0x4000100Cu)
#define UART_RXDATA  (*(vuint32_t*)0x40001010u)

/* Communication channel indices */
#define CFG_DONE_FLAG    0u
#define TB_READY_FLAG    1u
#define TX_EXPECT_MB    10u
```

### C stimulus

```c
#define PI_CAPI_IMPLEMENTATION
#include "pi_capi.h"
#include "uart_regs.h"

static volatile uint8_t  rx_buf[256];
static volatile uint32_t rx_count = 0;

void uart_rx_isr(void) {
    uint8_t ch;
    PI_APB_R8(UART_RXDATA, ch);
    rx_buf[rx_count++] = ch;
}

int main(void) {
    PI_CAPI_STARTUP();
    PI_INFO("uart_test", "=== UART Loopback Test ===");

    /* Verify reset state (SV checker validates PRDATA for X/Z too) */
    PI_APB_RE32(UART_CR,  0x00000000u);
    PI_APB_RE32(UART_BRD, 0x00000000u);

    /* Configure baud rate  --  SV WCK monitor checks PRDATA wire */
    PI_APB_WCK32(UART_BRD, 0x000000A0u);

    /* Enable TX+RX+loopback  --  only verify the writable bits [4:0] */
    PI_APB_WCKM32(UART_CR, 0x00000013u, 0x0000001Fu);

    /* Install ISR and signal testbench */
    PI_INSTALL_ISR(UART_RX_VEC, uart_rx_isr);
    PI_FLAG_SET(CFG_DONE_FLAG);

    /* Wait for testbench to prepare receive data */
    PI_FLAG_WAIT(TB_READY_FLAG, 1u);

    /* Wait for TX ready, send test byte */
    PI_APB_WAIT_REM32(UART_SR, 0x00000001u, 0x00000001u, 500u);
    PI_APB_W8(UART_TXDATA, 0xA5u);

    /* Wait for RX (loopback) */
    PI_APB_WAIT_REM32(UART_SR, 0x00000002u, 0x00000002u, 500u);

    /* Verify no error bits set */
    PI_APB_REM32(UART_SR, 0x00000000u, 0x00000004u);

    /* Validate received byte */
    if (rx_count != 1u || rx_buf[0] != 0xA5u)
        PI_ERROR("uart_test", "Loopback byte mismatch");

    /* Verify error response on unmapped address */
    PI_APB_WERR32(UART_INVALID_ADDR, 0x00000000u);

    /* Disable and clean up */
    PI_APB_BCLR32(UART_CR, 0x00000013u);
    PI_UNINSTALL_ISR(UART_RX_VEC);

    PI_INFO("uart_test", "=== Test Complete ===");
    PI_CAPI_SHUTDOWN(0);
}
```

---

## 24. Quick-Reference Card

### Read operations

```
PI_<BUS>_R<N>    (addr, var)              Read into variable
PI_<BUS>_RE<N>   (addr, exp)              Read, exact compare
PI_<BUS>_REM<N>  (addr, exp, mask)        Read, compare, masked
PI_<BUS>_REI<N>  (addr, exp, cmp)         Read, compare, masked (alias for REM)
PI_<BUS>_RRE<N>  (addr, var, exp)         Read into var + compare
PI_<BUS>_RREM<N> (addr, var, exp, mask)   Read into var + compare + mask
PI_<BUS>_RELU<N> (addr, lo, hi)           Unsigned range check
PI_<BUS>_RELS<N> (addr, lo, hi)           Signed range check
```

### Write operations

```
PI_<BUS>_W<N>    (addr, data)             Write
PI_<BUS>_WR<N>   (addr, data)             Write + C-side readback
PI_<BUS>_WRM<N>  (addr, data, mask)       Write + C-side readback + mask
PI_<BUS>_WRI<N>  (addr, data, cmp)        Write + C-side readback + mask (alias for WRM)
PI_<BUS>_WRE<N>  (addr, data, exp)        Write + C-side readback vs expected
PI_<BUS>_WREM<N> (addr, data, exp, mask)  Write + C-side readback + expected + mask
PI_<BUS>_WREI<N> (addr, data, exp, cmp)   Write + C-side readback + expected + mask (alias for WREM)
PI_<BUS>_WRMR<N> (addr, data, mask)       Write + readback + verify non-writable bits retained
PI_<BUS>_WCK<N>  (addr, data)             Write + SV-side verify (X/Z safe)
PI_<BUS>_WCKM<N> (addr, data, mask)       Write + SV-side verify, masked
```

### Read-modify-write

```
PI_<BUS>_RMW<N>   (addr, data, mask)       Read, modify, write
PI_<BUS>_RMWR<N>  (addr, data, mask)       RMW + C-side readback verify
PI_<BUS>_RMWRE<N> (addr, data, mask, exp)  RMW + C-side readback vs expected
```

### Polling

```
PI_<BUS>_WAIT_RE<N>  (addr, exp, n)          Poll until exact match (max n attempts)
PI_<BUS>_WAIT_REM<N> (addr, exp, mask, n)    Poll until masked match (max n attempts)
PI_<BUS>_POLL<N>     (addr, exp)              Infinite poll until exact match
PI_<BUS>_POLLI<N>    (addr, exp, cmp)         Infinite poll until masked match
```

### Bit operations

```
PI_<BUS>_BSET<N> (addr, mask)    Read-set-write
PI_<BUS>_BCLR<N> (addr, mask)    Read-clear-write
PI_<BUS>_BINV<N> (addr, mask)    Read-invert-write
PI_<BUS>_BAND<N> (addr, mask)    Read-AND-write
```

### Error-response

```
PI_<BUS>_RERR<N> (addr)          Read expecting bus error
PI_<BUS>_WERR<N> (addr, data)    Write expecting bus error
```

### Messaging

```
PI_DEBUG (src, msg)              Level 0  --  hidden by default
PI_TRACE (src, msg)              Level 1  --  hidden by default
PI_INFO  (src, msg)              Level 2  --  always shown
PI_WARN  (src, msg)              Level 3  --  no error count increment
PI_ERROR (src, msg)              Level 4  --  increments error count
PI_FATAL (src, msg)              Level 5  --  writes EXIT_CODE, exits
PI_ID_<SEV>(id, msg)             Same with separate id field
PI_<SEV>8/16/32/64(msg, val)     Append formatted value
PI_<SEV>ADDR(msg, addr)          Append formatted address
PI_<SEV>STR(msg, comment)        Append string comment
PI_ID_<SEV>8/16/32/64(id,m,v)    ID + formatted value
PI_ID_<SEV>ADDR(id, msg, addr)   ID + formatted address
PI_ID_<SEV>STR(id, msg, str)     ID + string comment
PI_SHOW8/16/32/64/A(src,lbl,v)   Display value at TRACE level
PI_SET_EXIT_CODE(code)           Set top-nibble exit reason
```

### Communication (memory-mapped, no DPI)

```
PI_FLAG_SET(n)               Write 1 to FLAG[n]
PI_FLAG_CLEAR(n)             Write 0 to FLAG[n]
PI_FLAG_CHECK(n, var)        Read FLAG[n] into var
PI_FLAG_WAIT(n, state)       Poll FLAG[n] until == state

PI_TRIGGER_SET(n)            Write 1 to TRIGGER[n]
PI_TRIGGER_GET(n)            Poll TRIGGER[n] until set, then clear
PI_TRIG_PUT(n)               Alias for PI_TRIGGER_SET
PI_TRIG_GET(n)               Alias for PI_TRIGGER_GET

PI_MB_PUT8/16/32/64(n, data) Write data, set valid
PI_MB_GET8/16/32/64(n, &var) Poll valid, read data, clear valid
PI_MBOX_PUT<N>(n, data)        Alias for PI_MB_PUT<N>
PI_MBOX_GET<N>(n, &var)        Alias for PI_MB_GET<N>

PI_BARR_SET_THRESH(n, th)    Set barrier threshold
PI_BARR_WAIT(n)              Arrive at barrier, wait for release
```

### ISR management

```
PI_ISR_INIT()                Init all vectors to fatal default handler
PI_INSTALL_ISR(vec, func)    Install user ISR
PI_UNINSTALL_ISR(vec)        Restore fatal default handler
```

### Startup / shutdown

```
PI_CAPI_STARTUP()            Call from crt0 before main()
PI_CAPI_SHUTDOWN(ret)        Reads PI_COMM_SVERR, writes PI_COMM_EXIT
PI_ERROR_COUNT()             C-side error count
PI_FAIL_STATUS()             1 if last macro failed
```

### Timing / Random / Sequence

```
PI_DELAY_FS/PS/NS/US/MS/S(v) Delay at least v femtoseconds/picoseconds/...
PI_RAND_GET8/16/32/64(&var)  Uniform random value
PI_RAND_RANGE8/16/32/64(&v,l,h) Random in [low,high]
PI_SEQUENCE_SEND(seqr, seq)  Launch UVM sequence (non-blocking)
PI_SEQUENCE_DO(seqr, seq)    Launch UVM sequence (blocking)
```

### Pragma / Cast / Address

```
PI_NULL                       Null pointer constant
REG8/16/32/64(addr)           Integer-to-MMIO-location
REG(type, addr)               Typed MMIO location
OFFSET8/16/32/64(loc, off)    Byte-offset from location
CAST(type, value)             Simple type cast
RECAST(type, arg)             Type re-cast (type punning)
VRCAST(type, arg)             Volatile type re-cast
```

### Supported buses

| Tag | Full name |
|---|---|
| `AHB` | High-performance on-chip bus |
| `APB` | Low-power peripheral bus |
| `AXI` | Extensible interface, v3 |
| `AXI4` | Extensible interface, v4 |
| `AXI4S` | Streaming interface |
| `ACE` | Cache-coherency extensions |

### WCK vs WR comparison

| | `WR`/`WRM` | `WCK`/`WCKM` |
|---|---|---|
| Where comparison runs | C (volatile read) | SV (bus wire capture) |
| Detects X/Z on data bus | No  --  X collapses silently | **Yes**  --  `$isunknown()` |
| Detects uninitialised regs | No | **Yes** |
| Detects missing mux defaults | No | **Yes** |
| Works on bare-metal | Yes | Yes (write+read, C discards value) |
| Works on emulation | Yes | Yes |
| Requires SV WCK monitor | No | Yes (instantiate in ip_specific file) |

### Compile-time defines

| Define | Side | Default | Effect |
|---|---|---|---|
| `PI_CAPI_IMPLEMENTATION` | C | — | Emit the kit's function bodies; set in exactly one `.c` file (§3.3) |
| `DISABLE_INTERFACE_CHECK` | SV | off | Compile out all checkers/monitors/clkrst/interfaces/conns for gate-level; comm slave stays (§22.7) |
| `PI_ENABLE_LIVENESS` | SV | off | Activate the unbounded `##[1:$]` liveness properties (§19) |
| `PI_USE_AHB/APB/AXI4/AXI4S/ACE` | SV | off | Select which bus files `pi_bus_includes.svh` pulls in (§22) |

Per-bus conn knobs (defaults shown): `CHECK_CLKRST(1)`, `CLK_CHECK_ACTIVITY(1)`,
`CLK_PERIOD_PS(0)` (0 = no frequency/glitch check), `RST_MIN_PS(1_000)` — see §19.1.

---

## 25. Communication Channel Configuration Files

> **These two files are the only place where SoC-specific addresses and
> channel assignments are defined. They belong to your project and must be
> edited for every new IP-under-verification.**

### 25.1 Why a dedicated configuration file?

The kit uses `PI_COMM_BASE` as the base address of the communication slave in
the SoC memory map. The default (`0xFFFF_0000`) is a simulation-only sentinel.
For your SoC, this address must:
- Not overlap any real DUT register
- Be reachable by the C stimulus through the bus fabric
- Match `PI_COMM_BASE` in `pi_comm_cfg_pkg.sv` (auto-defaults to all WCK monitors)

Channel indices (flag 0, trigger 256, mailbox 512 ...) are just numbers; giving
them named constants prevents mistakes when the same index is used in both C
and SV code.

### 25.2 `ip_specific/pi_comm_cfg.h`  --  C-side

This is the single authoritative source for channel assignments on the C side.

**Include order in your main C file:**

```c
#define PI_CAPI_IMPLEMENTATION
#include "ip_specific/pi_comm_cfg.h"   /* defines PI_COMM_BASE and channel names */
#include "pi_capi.h"                    /* uses PI_COMM_BASE via #ifndef guard   */
```

**Annotated extract:**

```c
/* Base address of the testbench communication slave in your SoC map */
#define PI_COMM_BASE   0xFFFF0000u      /* <- change for your project */

/* FLAGS  --  sticky, one-direction per index --------------------------- */
#define PI_FLAG_CFG_DONE        0u      /* C->SV: config complete        */
#define PI_FLAG_TB_DATA_READY   1u      /* SV->C: receive data prepared  */
#define PI_FLAG_TB_ABORT        2u      /* SV->C: testbench error abort  */

/* TRIGGERS  --  self-clearing, one-direction per index ------------------- */
#define PI_TRIG_C_READY       256u      /* C->SV: ready for next beat    */
#define PI_TRIG_TX_DONE       257u      /* C->SV: transmit complete      */

/* MAILBOXES  --  64-bit data + valid, one-direction ---------------------- */
#define PI_MB_CFG_PARAMS      512u      /* SV->C: baud-rate + length     */
#define PI_MB_TX_CRC          513u      /* C->SV: expected CRC-32        */
#define PI_MB_RX_EXPECT_BYTE  514u      /* SV->C: per-beat receive data  */
```

Usage in C:

```c
PI_FLAG_WAIT(PI_FLAG_TB_DATA_READY, 1u);   /* wait for SV to signal ready */
PI_FLAG_SET(PI_FLAG_CFG_DONE);             /* tell SV: config done        */
PI_MB_GET32(PI_MB_CFG_PARAMS, baud_div);   /* read baud rate from SV      */
PI_TRIG_SET(PI_TRIG_C_READY);             /* signal SV: ready for beat   */
```

### 25.3 `ip_specific/pi_comm_cfg_pkg.sv`  --  SV-side mirror

This package must mirror `pi_comm_cfg.h` exactly. Import it in your testbench:

```systemverilog
import pi_comm_cfg_pkg::*;

// SV testbench sends configuration parameters before the test starts
u_pi_tb.pi_tb_put_mb(PI_MB_CFG_PARAMS, {32'h0, 16'd160, 16'd64});

// SV testbench waits for C to finish configuration
u_pi_tb.pi_tb_wait_flag(PI_FLAG_CFG_DONE, 1'b1);

// SV testbench signals data is ready
u_pi_tb.pi_tb_set_flag(PI_FLAG_TB_DATA_READY);
```

### 25.6 Unified COMM_BASE — Set Once, Propagate Everywhere

**COMM_BASE is configured in exactly TWO files** (one per language domain):

| File | Language | What to set |
|---|---|---|
| `ip_specific/pi_comm_cfg.h` | C | `#define PI_COMM_BASE  0xFFFF0000u` |
| `ip_specific/pi_comm_cfg_pkg.sv` | SV | `parameter longint unsigned PI_COMM_BASE = 64'hFFFF_0000;` |

**You do NOT need to pass COMM_BASE to individual WCK monitors or connection
modules.**  All `pi_wck_mon_*` and `pi_*_conn` modules default their `COMM_BASE`
parameter from `pi_comm_cfg_pkg::PI_COMM_BASE` automatically.

```systemverilog
// OLD (before): had to pass COMM_BASE to every instance
pi_wck_mon_ahb #(.BUS_INSTANCE("AHB_CFG"), .COMM_BASE(64'hFFFF_0000), ...)
    u_wck (.HCLK(clk), ...);

// NEW (now): COMM_BASE auto-defaults from the config package
pi_wck_mon_ahb #(.BUS_INSTANCE("AHB_CFG"), .HSIZE_BITS(32))
    u_wck (.HCLK(clk), ...);

// Or even simpler with the connection bundle:
pi_ahb_conn #(.BUS_INSTANCE("AHB_CFG"), .HSIZE_BITS(32))
    u_ahb (.if(ahb_cfg_if));
```

**Override per-instance** only if a specific bus interface needs a different
exclusion window (e.g., if a bus has a different address map):

```systemverilog
pi_wck_mon_ahb #(.BUS_INSTANCE("AHB_ALT"), .COMM_BASE(64'hA000_0000))
    u_wck_alt (.HCLK(clk), ...);
```

**Keeping the two files in sync** — every time you change PI_COMM_BASE:

1. Update `pi_comm_cfg.h` (C side)
2. Update `pi_comm_cfg_pkg.sv` (SV side)
3. Run the sync check:
```bash
grep -E "^#define PI_(FLAG|TRIG|MB)_" ip_specific/pi_comm_cfg.h | \
  awk '{print $2, $3}' | sort > /tmp/c_channels.txt
grep -E "parameter.*PI_(FLAG|TRIG|MB)_" ip_specific/pi_comm_cfg_pkg.sv | \
  awk '{print $4, $5}' | tr -d ';' | sort > /tmp/sv_channels.txt
diff /tmp/c_channels.txt /tmp/sv_channels.txt && echo "IN SYNC" || echo "MISMATCH"
```

> **Note:** `COMM_SIZE` defaults to `64'h0000_1800` (6 KB) in all modules.
> Override only if your communication slave needs a different window size.

---

---

## 26. Complete Message Output Reference

This section shows the **exact verbatim output** produced by every macro and
every SV checker in every scenario  --  both passing and failing cases. Two log
streams are generated simultaneously:

| Stream | Destination | Generated by |
|---|---|---|
| C stderr | terminal / log redirected from C process | PI_* macros |
| Simulator log | VCS/Questa/Xcelium simulation transcript | `$display`, `$error` |

---

### 26.1 Messaging macros  --  C stderr output

#### `PI_DEBUG`

```
[PI DEBUG][dma_test] Source address register written  (dma_test.c:47)
```

#### `PI_TRACE`

```
[PI TRACE][uart_test] Entering uart_configure()  (uart_test.c:23)
```

#### `PI_INFO`

```
[PI INFO ][uart_test] === UART Loopback Test Starting ===  (uart_test.c:15)
```

#### `PI_WARN`

```
================================================================================
[PI WARN ][uart_test] FIFO fill level above 75%  --  bandwidth may degrade
  WARNING at uart_test.c, line 89, function 'test_uart_throughput'
  This condition is suspicious but the simulation continues.
================================================================================
```

#### `PI_ERROR`

```
================================================================================
[PI API ERROR]  PI_ERROR   --   STIMULUS bus   --   Explicit error reported by stimulus
================================================================================
  Source   : uart_test
  Message  : Received byte count does not match expected count
  Source File  : uart_test.c
  Source Line  : 134
  Function     : validate_rx_buffer
  Explanation: The C test code explicitly called PI_ERROR.
  This always represents a definite fault detected by the
  stimulus itself, not by a macro comparison.
================================================================================
```

#### `PI_FATAL`

```
================================================================================
[PI FATAL][uart_test] SIMULATION ABORTED
  Message : Null pointer passed to DMA descriptor setup  --  cannot continue
  Source File  : dma_test.c
  Source Line  : 67
  Function     : setup_dma_descriptor
  All 2 previously accumulated errors are also recorded.
  Exit code: 0x12
================================================================================
```

#### `PI_SHOW32`

```
[PI TRACE][clk_test] Measured PLL output frequency (Hz) = 0x017D7840  (clk_test.c:55)
```

#### `PI_SHOW8`

```
[PI TRACE][uart_test] Received byte = 0xA5  (uart_test.c:112)
```

#### Value-appending variants  --  `PI_INFO32` / `PI_INFO8`

**C code:**
```c
PI_INFO32("DMA source address set to", src_addr);   /* src_addr = 0x20001000 */
PI_INFO8 ("Status byte", status);                    /* status   = 0xA5       */
```

**C stderr output:**
```
[PI INFO ] DMA source address set to = 0x20001000  (dma_test.c:52)
[PI INFO ] Status byte = 0xA5  (dma_test.c:53)
```

#### Value-appending at ERROR severity  --  `PI_ERROR8`

**C code:**
```c
PI_ERROR8("Unexpected status byte", status);         /* status = 0x3C */
```

**C stderr output** (increments the error count):
```
================================================================================
[PI API ERROR]  PI_ERROR   --   STIMULUS bus   --   Explicit error reported by stimulus
================================================================================
  Message  : Unexpected status byte = 0x3C
  Source File  : dma_test.c
  Source Line  : 61
  Function     : validate_status
================================================================================
```

#### ID-prefixed variants  --  `PI_ID_INFO` / `PI_ID_INFO32`

**C code:**
```c
PI_ID_INFO  ("dma_test", "Transfer complete");
PI_ID_INFO32("dma_test", "Bytes moved", n_bytes);    /* n_bytes = 0x00000400 */
```

**C stderr output:**
```
[PI INFO ][dma_test] Transfer complete  (dma_test.c:70)
[PI INFO ][dma_test] Bytes moved = 0x00000400  (dma_test.c:71)
```

#### Address and string variants  --  `PI_INFOADDR` / `PI_INFOSTR`

**C code:**
```c
PI_INFOADDR("Register base address at", base_addr);  /* base_addr = 0x40001000 */
PI_INFOSTR ("Configuration", "UART loopback mode enabled");
```

**C stderr output** (address width follows `sizeof(pi_addr_t)`):
```
[PI INFO ] Register base address at @ 0x0000000040001000  (uart_test.c:18)
[PI INFO ] Configuration : UART loopback mode enabled  (uart_test.c:19)
```

> The same pattern applies at every severity: `PI_DEBUG/TRACE/INFO/WARN/ERROR/FATAL`
> each have `<N>` (8/16/32/64), `ADDR`, `STR`, and `PI_ID_*` forms. WARN wraps the
> line in a separator block; ERROR/FATAL use the full report block shown above and
> additionally increment the error count / terminate. See §35 for the full matrix.

#### Maximum error count reached

```
[PI API FATAL] Maximum error count (15) reached.  Aborting test.
  Exit code: 0x2F
```

---

### 26.2 Read mismatch  --  `PI_APB_RE32`

Triggered when the register returns a value different from the expected.

**C code:**
```c
PI_APB_RE32(UART_CR, 0x00000003u);   /* expect TX+RX enable bits set */
```

**Actual register value:** `0x00000001` (only bit 0 set; bit 1 missing)

**C stderr output:**

```
================================================================================
[PI API ERROR]  PI_APB_RE32   --   APB bus   --   Read data does NOT match expected value  --  COMPARISON FAILED
================================================================================
  Source File  : uart_test.c
  Source Line  : 47
  Function     : test_uart_init
--------------------------------------------------------------------------------
  Bus Protocol : APB
  Bus Address  : 0x40001000
  Expected     : 0x00000003  (binary: 0000_0000_0000_0000_0000_0000_0000_0011)
  Actual Read  : 0x00000001  (binary: 0000_0000_0000_0000_0000_0000_0000_0001)
  Diff (XOR)   : 0x00000002  (binary: 0000_0000_0000_0000_0000_0000_0000_0010)
  Failing Bits : [1]
  Compare Mask : 0xFFFFFFFF  (all bits compared)
--------------------------------------------------------------------------------
  POSSIBLE CAUSES:
  (a) Register was not written correctly before this read.
      Use PI_APB_WCK32 (SV-side check) to detect X/Z on the bus.
  (b) Register has read-clear, auto-clear, or W1C behaviour.
  (c) Another master modified the register between write and read.
  (d) DUT functional defect in the register implementation.
  (e) Address 0x40001000 decoded to the wrong slave.
  (f) Bus protocol violation corrupted the data phase  -- 
      check the SV protocol checker output for this bus.
================================================================================
```

---

### 26.3 Masked read mismatch  --  `PI_AHB_REM32`

**C code:**
```c
PI_AHB_REM32(DMA_STATUS, 0x00000005u, 0x0000000Fu);
/* expect bits[3:0] = 0b0101; actual bits[3:0] = 0b0001 */
```

**C stderr output:**

```
================================================================================
[PI API ERROR]  PI_AHB_REM32   --   AHB bus   --   Read data does NOT match expected value  --  COMPARISON FAILED
================================================================================
  Source File  : dma_test.c
  Source Line  : 78
  Function     : check_dma_status
--------------------------------------------------------------------------------
  Bus Protocol : AHB
  Bus Address  : 0x40002004
  Expected     : 0x00000005  (binary: 0000_0000_0000_0000_0000_0000_0000_0101)
  Actual Read  : 0x00000001  (binary: 0000_0000_0000_0000_0000_0000_0000_0001)
  Diff (XOR)   : 0x00000004  (binary: 0000_0000_0000_0000_0000_0000_0000_0100)
  Failing Bits : [2]
  Compare Mask : 0x0000000F  (only bits [3:0] compared; upper bits ignored)
================================================================================
```

---

### 26.4 Write-then-readback mismatch  --  `PI_APB_WR32`

**C code:**
```c
PI_APB_WR32(UART_BRD, 0x000000A0u);
/* readback returns 0x00000000  --  register did not store the value */
```

**C stderr output:**

```
================================================================================
[PI API ERROR]  PI_APB_WR32   --   APB bus   --   Read data does NOT match expected value  --  COMPARISON FAILED
================================================================================
  Source File  : uart_test.c
  Source Line  : 31
  Function     : configure_baud_rate
--------------------------------------------------------------------------------
  Bus Protocol : APB
  Bus Address  : 0x40001008
  Write Data   : 0x000000A0  (binary: 0000_0000_0000_0000_0000_0000_1010_0000)
  Expected     : 0x000000A0  (binary: 0000_0000_0000_0000_0000_0000_1010_0000)
  Actual Read  : 0x00000000  (binary: 0000_0000_0000_0000_0000_0000_0000_0000)
  Diff (XOR)   : 0x000000A0  (binary: 0000_0000_0000_0000_0000_0000_1010_0000)
  Failing Bits : [5], [7]
  Compare Mask : 0xFFFFFFFF  (all bits compared)
================================================================================
```

---

### 26.5 Timeout  --  `PI_AHB_WAIT_RE32`

**C code:**
```c
PI_AHB_WAIT_RE32(DMA_STATUS, 0x00000001u, 1000u);
/* DMA never set the DONE bit; last read returned 0x00000000 */
```

**C stderr output:**

```
================================================================================
[PI API ERROR]  PI_AHB_WAIT_RE32   --   AHB bus   --   TIMEOUT  --  expected data never appeared within the read limit
================================================================================
  Source File  : dma_test.c
  Source Line  : 95
  Function     : wait_for_dma_done
--------------------------------------------------------------------------------
  Bus Protocol : AHB
  Bus Address  : 0x40002000
  Expected     : 0x00000001
  Last Read    : 0x00000000
  Compare Mask : 0xFFFFFFFF
  Still failing: [0]
  Max Attempts : 1000
--------------------------------------------------------------------------------
  POSSIBLE CAUSES:
  (a) Hardware event that should set the bit has not occurred.
  (b) 1000 attempts insufficient  --  increase or set to 0 (infinite).
  (c) Target clock domain ungated or in reset.
  (d) DUT functional bug preventing the bit from being set.
================================================================================
```

---

### 26.6 Masked timeout  --  `PI_APB_WAIT_REM32`

**C code:**
```c
PI_APB_WAIT_REM32(IRQ_STATUS, 0x00000007u, 0x00000007u, 500u);
/* expected bits[2:0]=0b111; last read had bits[2:0]=0b011 */
```

**C stderr output:**

```
================================================================================
[PI API ERROR]  PI_APB_WAIT_REM32   --   APB bus   --   TIMEOUT  --  expected data never appeared within the read limit
================================================================================
  Source File  : irq_test.c
  Source Line  : 114
  Function     : wait_all_irqs
--------------------------------------------------------------------------------
  Bus Protocol : APB
  Bus Address  : 0x40001040
  Expected     : 0x00000007
  Last Read    : 0x00000003
  Compare Mask : 0x00000007
  Still failing: [2]
  Max Attempts : 500
================================================================================
```

---

### 26.7 Unsigned range failure  --  `PI_APB_RELU32`

**C code:**
```c
PI_APB_RELU32(ADC_RESULT, 0x00000200u, 0x00000800u);
/* ADC returned 0x00000100  --  below the acceptable minimum */
```

**C stderr output:**

```
================================================================================
[PI API ERROR]  PI_APB_RELU32   --   APB bus   --   Read data is OUTSIDE the expected range
================================================================================
  Source File  : adc_test.c
  Source Line  : 62
  Function     : verify_adc_range
--------------------------------------------------------------------------------
  Bus Protocol : APB
  Bus Address  : 0x40003000
  Expected Low : 512
  Expected High: 2048
  Actual Value : 256
  Comparison   : Unsigned
--------------------------------------------------------------------------------
  POSSIBLE CAUSES:
  (a) Hardware not yet in expected state  --  use WAIT_RE32 to poll.
  (b) DUT functional bug causing out-of-range value.
  (c) Expected range [512,2048] incorrect.
================================================================================
```

---

### 26.8 ISR installation error  --  vector out of range

**C code:**
```c
PI_INSTALL_ISR(200u, my_handler);   /* system has only 64 vectors */
```

**C stderr output:**

```
================================================================================
[PI API ERROR] PI_INSTALL_ISR: vector 200 out of range (max 63).
  Ignored to prevent buffer overrun.
  isr_test.c:18  'setup_interrupts'
================================================================================
```

---

### 26.9 Unexpected interrupt  --  default fatal ISR fires

**C stderr output:**

```
================================================================================
[PI API FATAL] UNEXPECTED INTERRUPT  --  no handler installed
  An interrupt fired for a vector that has no user ISR.
  This is treated as a fatal error.  Investigate:
  (a) A hardware block fired an unanticipated interrupt.
  (b) The interrupt vector table was corrupted by a wild pointer.
  (c) PI_UNINSTALL_ISR was not called after the expected interrupt.
  Install a handler with PI_INSTALL_ISR before the triggering op.
================================================================================
```

---

### 26.10 Simulation end  --  PASS

Written to the **simulator log** by `pi_comm_slave` when C writes `PI_COMM_EXIT`:

```
================================================================================
[PI COMM SLAVE] C stimulus wrote EXIT_CODE = 0x00
  Result      : PASS
  C errors    : embedded in exit code low nibble
  SV errors   : 0  (from protocol checkers + WCK monitors)
================================================================================
```

---

### 26.11 Simulation end  --  FAIL

```
================================================================================
[PI COMM SLAVE] C stimulus wrote EXIT_CODE = 0x13
  Result      : FAIL
  C errors    : embedded in exit code low nibble (3 errors)
  SV errors   : 1  (from protocol checkers + WCK monitors)
================================================================================
** Error: [PI API] Test FAILED  --  exit code 0x13, SV errors = 1
```

---

### 26.12 AHB protocol violation  --  X/Z on HTRANS

Written to the **simulator log** by `pi_ahb_checker`:

```
** Error: [PI AHB CHECKER][1050 ns][AHB_CFG_SLV0] RULE VIOLATION: HTRANS_X
  HTRANS contains X or Z on the rising edge of HCLK.
  Cause: HTRANS must always be a valid 2-bit value.
  X/Z typically means the master is not properly reset or the
  reset sequence did not correctly initialise the HTRANS register.
  Action: Ensure HRESETn is asserted long enough to initialise
  all master outputs, and that no undriven net drives HTRANS.
```

---

### 26.13 AHB protocol violation  --  address misalignment

```
** Error: [PI AHB CHECKER][2100 ns][AHB_CFG_SLV0] RULE VIOLATION: ADDR_UNALIGNED
  HADDR is not aligned to the transfer size indicated by HSIZE.
  The AHB protocol requires that HADDR[log2(bytes_per_beat)-1:0]
  be zero for every transfer.  An unaligned address means the data
  bytes do not correspond to the natural byte lanes of the bus,
  which causes the slave to read/write the wrong byte lanes.
  Example: HSIZE=3'b010 (32-bit) requires HADDR[1:0]==2'b00.
           Violating this means bytes 1..3 of the word are at the
           address, but byte 0 (the address given) is the LSB of a
           different word boundary.
  Action: Ensure the C stimulus address for this bus macro is a
  multiple of the transfer size.  E.g., use a 4-byte-aligned address
  for PI_AHB_W32().
```

---

### 26.14 AHB protocol violation  --  ERROR response not two cycles

```
** Error: [PI AHB CHECKER][3800 ns][AHB_CFG_SLV0] RULE VIOLATION: ERROR_RESP_NOT_TWO_CYCLES
  The slave signalled HRESP=ERROR with HREADY=0 (first ERROR cycle)
  but did NOT follow with HRESP=ERROR and HREADY=1 in the next cycle.
  The AHB protocol mandates that an error response spans exactly two
  cycles: HRESP=ERROR,HREADY=0 followed by HRESP=ERROR,HREADY=1.
  Without the second cycle, the master cannot recognise the error
  and may proceed with a corrupted data phase.
  Cause: The slave is returning HRESP=OKAY or de-asserting HRESP=ERROR
  prematurely.  Action: Ensure the slave holds HRESP=ERROR for
  exactly two clock cycles when signalling an error response.
```

---

### 26.15 APB protocol violation  --  PENABLE not asserted after SETUP

```
** Error: [PI APB CHECKER][5200 ns][APB_STATUS_SLV0] RULE VIOLATION: PENABLE_NOT_ASSERTED_AFTER_SETUP
  PSEL was asserted (SETUP phase) but PENABLE was NOT asserted in
  the immediately following clock cycle (ACCESS phase).
  The APB protocol requires exactly one SETUP cycle (PSEL=1,
  PENABLE=0) followed immediately by the ACCESS cycle (PSEL=1,
  PENABLE=1).  Omitting or delaying PENABLE means the transfer
  never completes from the slave's perspective.
  Cause: The APB bridge has extra latency in its PENABLE assertion
  logic, or PENABLE is gated by a condition that is not met.
  Action: Ensure the bridge asserts PENABLE one cycle after PSEL.
```

---

### 26.16 APB protocol violation  --  X/Z on PRDATA at completion

```
** Error: [PI APB CHECKER][6100 ns][APB_STATUS_SLV0] RULE VIOLATION: PRDATA_X_AT_COMPLETION
  PRDATA contains X or Z at transfer completion for a READ transfer
  (PSEL=PENABLE=PREADY=1, PWRITE=0).
  The APB bridge samples PRDATA exactly at the rising edge where
  PREADY goes high.  An X or Z on PRDATA at this point means the
  bridge will capture undefined data, which will be forwarded to
  the CPU as the register value.  This will cause incorrect
  behaviour in any C stimulus that reads this register.
  Action: Ensure the slave drives a valid PRDATA value before
  asserting PREADY.  Specifically check whether the slave's
  PRDATA mux has a default/else clause that covers all addresses.
```

---

### 26.17 AXI4 protocol violation  --  AWVALID deasserted without AWREADY

```
** Error: [PI AXI4 CHECKER][8400 ns][AXI4_DMA_MST0] RULE VIOLATION: AWVALID_DEASSERTED_WITHOUT_READY
  AWVALID deasserted before AWREADY was seen.
  Once a master asserts AWVALID it must hold it high until the
  slave asserts AWREADY to complete the handshake.  Prematurely
  deasserting AWVALID withdraws the address before the slave has
  had a chance to accept it, permanently losing the write address.
  The slave may then wait indefinitely for a write data burst that
  belongs to this lost address, deadlocking the write channel.
  Action: Ensure the master holds AWVALID=1 until AWREADY=1 is
  observed on the same rising ACLK edge.
```

---

### 26.18 AXI4 protocol violation  --  X/Z on WDATA

```
** Error: [PI AXI4 CHECKER][9000 ns][AXI4_DMA_MST0] RULE VIOLATION: WDATA_X
  WDATA contains X or Z on a byte lane that WSTRB marks as enabled.
  WSTRB[i]=1 means byte lane i of WDATA contains valid write data.
  If WDATA[8i+7:8i] is X/Z when WSTRB[i]=1, the slave will store
  an undefined value into the target register byte lane.  This causes
  silent data corruption that the C stimulus cannot detect directly
  because the volatile read will return the X-collapsed value.
  Action: Drive WDATA fully from a reset/initialised source before WVALID.
```

---

### 26.19 AXI4 deadlock detection  --  AW channel stall

```
** Error: [PI AXI4 CHECKER][12000 ns][AXI4_DMA_MST0] RULE VIOLATION: AW_CHANNEL_STALL
  AWVALID has been asserted for more than MAX_LATENCY cycles
  without AWREADY being asserted.  This indicates a stall on the
  write address channel.
  Possible causes:
  (a) The slave's write address buffer is full because outstanding
      write transactions have not yet received BVALID responses.
  (b) The slave is in a state where it cannot accept new addresses.
  (c) AWREADY is driven by a combinational path that depends on
      WVALID or other signals that are not asserted, creating an
      unwanted dependency that deadlocks the channel.
  Action: Enable waveform tracing on AWREADY and the slave's
  internal write-address FIFO fill level.
```

---

### 26.20 AXI4-Stream violation  --  TVALID deasserted without TREADY

```
** Error: [PI AXI4S CHECKER][14500 ns][AXI4S_DATA_MST0] RULE VIOLATION: TVALID_DEASSERTED_WITHOUT_TREADY
  TVALID deasserted before TREADY was asserted.  The AXI4-Stream
  protocol requires that once the master asserts TVALID, it must
  hold it high until the slave asserts TREADY to complete the
  handshake.  Premature deassertion of TVALID loses the current
  data beat, breaking the packet boundary that TLAST establishes.
  This will cause the slave to receive an incomplete packet.
  Action: Latch TVALID once asserted; clear it only after TREADY=1.
```

---

### 26.21 AXI4-Stream violation  --  TSTRB without TKEEP

```
** Error: [PI AXI4S CHECKER][15200 ns][AXI4S_DATA_MST0] RULE VIOLATION: TSTRB_WITHOUT_TKEEP
  TSTRB has a bit set (=1) where the corresponding TKEEP bit is 0
  (null byte).  This is illegal by protocol rule.
  TSTRB[i]=1 indicates a data byte (not a position byte) which
  requires TKEEP[i]=1 (the byte lane carries valid data).  Asserting
  TSTRB without the corresponding TKEEP means the master claims the
  lane contains data while simultaneously marking it as null,
  an incoherent state that causes undefined slave behaviour.
  Action: Fix the TSTRB generation to be a subset of TKEEP at all times.
  Specifically: TSTRB = TSTRB & TKEEP must hold as an invariant.
```

---

### 26.22 ACE violation  --  ACVALID deasserted without ACREADY

```
** Error: [PI ACE CHECKER][18000 ns][ACE_CACHE_MST0] RULE VIOLATION: ACVALID_DEASSERTED_WITHOUT_ACREADY
  ACVALID deasserted before ACREADY was seen on the snoop address
  channel.  The interconnect must hold ACVALID=1 until the cache
  agent accepts the snoop request with ACREADY=1.
  Premature deassertion of ACVALID means the cache agent never
  processes the snoop.  This leaves the coherence state of the
  snooped cache line in an inconsistent state: the requesting
  master will proceed assuming the snoop was completed, but the
  snooped cache agent still holds a modified copy.  This is a
  coherence violation that will cause incorrect data values.
  Action: Ensure the interconnect snoop controller holds ACVALID=1
  until ACREADY=1 is observed.
```

---

### 26.23 WCK monitor  --  X/Z on HRDATA (AHB)

Two simultaneous outputs: the **simulator log** fires first, then
C stderr prints the root-cause analysis.

**Simulator log:**

```
====================================================================
[PI WCK MON AHB][1250 ns][AHB_CFG_SLV0]  X/Z DETECTED ON HRDATA
====================================================================
  Bus Instance : AHB_CFG_SLV0
  HADDR        : 0x40001000
  HRDATA (raw) : xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx  <- contains X or Z
  Written data : 0x000000a0
--------------------------------------------------------------------
  HRDATA is X/Z.  The C BFM collapsed this to 0 or 1 before
  returning it to the volatile read.  The C comparison would
  have silently evaluated against garbage.
  Cause: register at 0x40001000 is uninitialised (reset not applied),
  or the HRDATA mux has no default clause for this address.
====================================================================
** Error: [PI WCK MON AHB][AHB_CFG_SLV0] X/Z on HRDATA at 0x40001000
```

**C stderr (root-cause analysis, printed after the SV $error):**

```
================================================================================
[PI API ERROR]  PI_AHB_WCK32   --   AHB bus   --   WRITE INTEGRITY CHECK FAILED
  SV monitor detected failure on the physical bus wire.
  See the [$error] message above for raw signal values.
================================================================================
  Source File  : uart_test.c
  Source Line  : 31
  Function     : configure_baud_rate
--------------------------------------------------------------------------------
  Bus Protocol : AHB
  Bus Address  : 0x40001000
  Written Data : 0x000000A0  (binary: 0000_0000_0000_0000_0000_0000_1010_0000)
--------------------------------------------------------------------------------
  ROOT CAUSE ANALYSIS  --  WRITE INTEGRITY FAILURE:
  SV WCK monitor detected the failure on the physical bus wire.
  See the [$error] message above for the raw X/Z or mismatch detail.

  (a) Read-only or partially read-only register.
      Use PI_AHB_WCKM32 with mask = writable bits only.
  (b) Write-enable / access lock not released before write.
  (c) Hardware auto-modification (auto-clear, range clamp, state
      machine override) changed the value immediately after write.
  (d) Clock domain crossing: write not yet propagated.
      Insert PI_AHB_WAIT_RE32 after the write.
  (e) Address decode error: write went to wrong register.
  (f) Bus protocol violation corrupted the write data phase.
      Check SV protocol checker output for concurrent assertions.
  (g) Concurrent modification by another master between write/read.
  (h) X/Z on data bus: register flip-flops uninitialised, or HRDATA
      mux has no default clause for this address.
================================================================================
```

---

### 26.24 WCK monitor  --  value mismatch on HRDATA (AHB)

**Simulator log:**

```
====================================================================
[PI WCK MON AHB][2500 ns][AHB_CFG_SLV0]  READBACK MISMATCH
====================================================================
  Bus Instance   : AHB_CFG_SLV0
  HADDR          : 0x40001000
  Written data   : 0x000000a0
  HRDATA (actual): 0x00000000
  XOR difference : 0x000000a0
--------------------------------------------------------------------
  The value on the HRDATA wire does not match the written value.
  C root-cause analysis printed to stderr.
====================================================================
** Error: [PI WCK MON AHB][AHB_CFG_SLV0] HRDATA mismatch at 0x40001000: got 0x0 expected 0xa0
```

**C stderr:** Same root-cause analysis as shown in Section 26.23.

---

### 26.25 WCK monitor  --  X/Z on PRDATA (APB)

**Simulator log:**

```
====================================================================
[PI WCK MON APB][3100 ns][APB_STATUS_SLV0]  X/Z DETECTED ON PRDATA
====================================================================
  Bus Instance : APB_STATUS_SLV0
  PADDR        : 0x40001008
  PRDATA (raw) : xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx  <- contains X or Z
  Written data : 0x000000a0
--------------------------------------------------------------------
  PRDATA is X/Z at APB transfer completion (PSEL=PENABLE=PREADY=1).
  The slave must drive PRDATA before asserting PREADY.
  Cause: register uninitialised, or PRDATA mux missing default.
====================================================================
** Error: [PI WCK MON APB][APB_STATUS_SLV0] X/Z on PRDATA at 0x40001008
```

---

### 26.26 WCK monitor  --  RRESP error on AXI4 readback

**Simulator log:**

```
====================================================================
[PI WCK MON AXI4][5800 ns][AXI4_DMA_MST0]  ERROR RESPONSE ON READBACK
====================================================================
  ARADDR  : 0x20000000
  RRESP   : 10 (SLVERR)
  The slave rejected the readback read.  RDATA is unreliable.
====================================================================
** Error: [PI WCK MON AXI4][AXI4_DMA_MST0] RRESP=10 at 0x20000000
```

---

### 26.27 AHB wait-state limit exceeded

```
** Error: [PI AHB CHECKER][7200 ns][AHB_DATA_SLV1] RULE VIOLATION: WAIT_STATES_EXCEEDED
  The slave has held HREADY low for more than WAIT_MAX consecutive
  cycles.  This indicates the slave is not responding in a timely
  manner, which will stall the entire AHB bus.
  WAIT_MAX is set to the value of the WAIT_MAX checker parameter.
  Causes:
  (a) The slave has a bug preventing it from completing the
      access and asserting HREADY.
  (b) The slave is waiting for a resource (e.g., memory arbitration)
      that is being held by another master without timeout.
  (c) The slave's clock domain is not toggling.
  Action: Examine why HREADYOUT from this slave is stuck low.
```

---

### Clock & reset checker messages (`pi_clkrst_checker`)

These are written to the **simulator log** by `pi_clkrst_checker`. Each
`pi_<bus>_conn` instantiates one automatically for its bus clock (the instance
label is `<BUS_INSTANCE>_<clk>`, e.g. `AHB_CFG_SLV0_HCLK`); standalone
instances use whatever `INSTANCE` string you pass. See §19.1.

---

### 26.28 Clock/reset violation  --  X/Z on the clock (`CLK_X`)

**SV instantiation (the "command"):**
```systemverilog
// Automatic, via any bus conn — checks the bus clock + reset:
pi_apb_conn #(.BUS_INSTANCE("APB_STATUS_SLV0"), .CHECK_CLKRST(1)) u_apb (.if(apb_if));
// or standalone, for a non-bus clock:
pi_clkrst_checker #(.INSTANCE("PROC_CLK")) u_proc (.CLK(dut.proc_clk), .RST_IN(dut.resetn));
```

**Scenario:** the clock net goes to X/Z after reset is released (e.g. an
ungated PLL output that was never enabled).

**Simulator log output:**
```
** Error: [PI CLKRST CHECKER][1200 ns][PROC_CLK] RULE VIOLATION: CLK_X
  The clock is X or Z while the block is out of reset.
  An unknown clock edge samples every synchronous element into X.
  Action: ensure the clock source (PLL / oscillator / clock gate) is
  enabled and driving a clean 0/1 before reset is released.
```

---

### 26.29 Clock/reset violation  --  X/Z on the reset (`RST_X`)

**Scenario:** the reset line is undriven / tri-stated at time 0.

**Simulator log output:**
```
** Error: [PI CLKRST CHECKER][0 ns][APB_STATUS_SLV0_PCLK] RULE VIOLATION: RST_X
  The reset line is X or Z.
  Flip-flops cannot resolve whether they are being reset, so the
  entire block powers up into an unknown state.  Action: drive the
  reset from a known 0/1 source at time 0 (a reset generator or the
  testbench), and make sure no tri-state path feeds it.
```

---

### 26.30 Clock/reset violation  --  clock stopped toggling (`CLK_STUCK`)

**SV instantiation (the "command"):**
```systemverilog
// CHECK_ACTIVITY=1 (default) arms the stuck-clock watchdog.
pi_clkrst_checker #(.INSTANCE("PROC_CLK"), .CHECK_ACTIVITY(1),
                    .MAX_IDLE_PS(1_000_000)) u_proc (.CLK(dut.proc_clk), .RST_IN(dut.resetn));
```

**Scenario:** a clock that should be free-running stops (clock-gate enable
stuck low, PLL lost lock) for longer than `MAX_IDLE_PS` while out of reset.

**Simulator log output:**
```
** Error: [PI CLKRST CHECKER][45000 ns][PROC_CLK] RULE VIOLATION: CLK_STUCK
  The clock stopped toggling while the block is out of reset.
  No edge was seen within the MAX_IDLE_PS watchdog window, so any
  in-flight bus transaction or state machine is frozen.  Action:
  check the clock gate enable, PLL lock, or clock-mux select that
  feeds this clock.  If this clock is *meant* to be gated off,
  instantiate this checker with CHECK_ACTIVITY = 0.
```

> A clock branch that is **legally** gated off (e.g. `axi_clk[3:0]`) should be
> checked with `CHECK_ACTIVITY(0)` so this watchdog is not armed.

---

### 26.31 Clock/reset violation  --  clock too slow / dropped edge (`CLK_SLOW`)

**SV instantiation (the "command"):**
```systemverilog
// Frequency policing is enabled only when CLK_PERIOD_PS > 0.
pi_axi4_conn #(.BUS_INSTANCE("AXI4_DMA"), .CLK_PERIOD_PS(2000),
               .CLK_PERIOD_TOL_PCT(10)) u_axi4 (.if(axi4_if));   // 500 MHz ±10%
```

**Scenario:** the posedge-to-posedge interval exceeds 2000 ps + 10 % (a missed
edge or a frequency droop).

**Simulator log output:**
```
** Error: [PI CLKRST CHECKER][33000 ns][AXI4_DMA_ACLK] RULE VIOLATION: CLK_SLOW
  The clock period is longer than the nominal period + tolerance.
  Either the frequency dropped or a posedge was dropped entirely.
  Action: verify the PLL/divider setting and that no clock gate is
  half-closing the clock.  Adjust CLK_PERIOD_PS / PERIOD_TOL_PCT
  if this rate is expected.
```

---

### 26.32 Clock/reset violation  --  clock glitch / runt pulse (`CLK_GLITCH`)

**Scenario:** two posedges arrive closer than the nominal period − tolerance
(a glitchy clock-mux switch). Requires `CLK_PERIOD_PS > 0`.

**Simulator log output:**
```
** Error: [PI CLKRST CHECKER][33100 ns][AXI4_DMA_ACLK] RULE VIOLATION: CLK_GLITCH
  The clock period is shorter than the nominal period - tolerance.
  A runt pulse / glitch produced two posedges too close together,
  which can double-clock flops and corrupt state.  Action: inspect
  the clock-mux / clock-gate for glitchy switching and ensure
  glitch-free clock-gating cells are used.
```

---

### 26.33 Clock/reset violation  --  reset pulse too narrow (`RST_WIDTH`)

**SV instantiation (the "command"):**
```systemverilog
pi_clkrst_checker #(.INSTANCE("PROC_CLK"), .MIN_RST_PS(10_000))   // need ≥10 ns
    u_proc (.CLK(dut.proc_clk), .RST_IN(dut.resetn));
```

**Scenario:** reset asserts and deasserts again in less than `MIN_RST_PS`.

**Simulator log output:**
```
** Error: [PI CLKRST CHECKER][500 ns][PROC_CLK] RULE VIOLATION: RST_WIDTH
  The reset pulse is narrower than MIN_RST_PS.
  A reset that deasserts too quickly may not propagate to every
  flop in the block, leaving part of the design un-reset.  Action:
  hold reset for the documented minimum number of cycles before
  releasing it (the synchronous-deassert window).
```

---

### 26.34 Clock/reset violation  --  no power-on reset (`RST_NEVER`)

**SV instantiation (the "command"):**
```systemverilog
// Opt-in: require a reset pulse before the first clock edge.
pi_clkrst_checker #(.INSTANCE("PROC_CLK"), .EXPECT_POR(1))
    u_proc (.CLK(dut.proc_clk), .RST_IN(dut.resetn));
```

**Scenario:** the clock begins toggling but reset was never asserted (testbench
forgot the power-on reset). Reported once, not on every edge.

**Simulator log output:**
```
** Error: [PI CLKRST CHECKER][100 ns][PROC_CLK] RULE VIOLATION: RST_NEVER
  The clock began toggling but no power-on reset was ever asserted.
  The block was never initialised, so its registers hold X.  Action:
  assert reset at time 0 and hold it across the first clock edges.
```

---

### 26.35 Output message flow  --  complete PASS scenario

```
Simulator log                          C stderr
-------------------------------------  ----------------------------------------
                                       [PI INFO ][uart_test] === UART Test ===
                                       [PI INFO ][uart_test] Verifying reset

                                       [PI INFO ][uart_test] Writing baud rate
[PI WCK MON APB][...] -> no output
(PRDATA == write_data, no X/Z)

                                       [PI INFO ][uart_test] Enabling UART
                                       [PI TRACE][uart_test] Entering ISR setup

                                       [PI INFO ][uart_test] Sending 0xA5
                                       [PI TRACE][uart_test] TX byte = 0xA5
                                       [PI INFO ][uart_test] Loopback OK

[PI COMM SLAVE] C stimulus wrote EXIT_CODE = 0x00
  Result      : PASS
  SV errors   : 0
================================================================================
```

---

### 26.36 Output message flow  --  FAIL scenario (X/Z + protocol violation)

```
Simulator log                          C stderr
-------------------------------------  ----------------------------------------
                                       [PI INFO ][uart_test] Writing baud rate

** Error: [PI AHB CHECKER][...] RULE VIOLATION: HRDATA_X
  HRDATA contains X or Z during the data phase of a read transfer.
  This is the most dangerous undefined-value scenario...

====================================================================            ================================================================================
[PI WCK MON AHB][...] X/Z DETECTED    [PI API ERROR]  PI_AHB_WCK32  --  AHB bus
  Bus Instance : AHB_CFG_SLV0          --  WRITE INTEGRITY CHECK FAILED
  HRDATA (raw) : xxxx...               SV monitor detected failure on the
** Error: [PI WCK MON AHB]...          physical bus wire.  See [$error] above.
====================================================================            ...root cause analysis...
                                       ================================================================================

** Error: [PI AHB CHECKER][...] RULE VIOLATION: WAIT_STATES_EXCEEDED
  The slave has held HREADY low for more than WAIT_MAX cycles...

[PI COMM SLAVE] C stimulus wrote EXIT_CODE = 0x12
  Result      : FAIL
  SV errors   : 2  (from protocol checkers + WCK monitors)
** Error: [PI API] Test FAILED  --  exit code 0x12, SV errors = 2
```

---

## 27. Ignore-Variant Macros (REI / WRI / WREI)

The **I** (Ignore) naming convention compares only the bits that are set to 1 in the compare-mask argument. These are naming aliases for the existing Mask (M) variants.

### `PI_<BUS>_REI<N>(address, expect_data, compare_mask)`

Alias for `PI_<BUS>_REM<N>`.  Read, apply compare_mask, compare with expect_data.

```c
PI_APB_REI32(UART_SR, 0x00000001u, 0x00000003u);  /* same as REM32 */
```

### `PI_<BUS>_WRI<N>(address, write_data, compare_mask)`

Alias for `PI_<BUS>_WRM<N>`.  Write, read back, compare masked-bits with write_data.

```c
PI_AHB_WRI32(UART_CR, 0x00000003u, 0x00000003u);  /* same as WRM32 */
```

### `PI_<BUS>_WREI<N>(address, write_data, expect_data, compare_mask)`

Alias for `PI_<BUS>_WREM<N>`.  Write, read back, compare masked-bits with separate expect_data.

---

## 28. Write-and-Retain Macro (WRMR)

`PI_<BUS>_WRMR<N>` implements the stricter write-check semantics: it verifies BOTH that
writable bits (mask=1) contain the written data AND that non-writable bits
(mask=0) retained their original pre-write value.

### `PI_<BUS>_WRMR<N>(address, write_data, mask)`

**What it does:**
1. Reads the original register value (`original`)
2. Writes `write_data`
3. Reads back the register
4. Computes the expected value: `expected = (write_data & mask) | (original & ~mask)`
5. Compares the full readback value against `expected`

```c
/* Verify bits [1:0] were set to 0b11 AND bits [31:2] did not change.
   This catches read-only bits that were accidentally modified. */
PI_APB_WRMR32(UART_CR, 0x00000003u, 0x00000003u);
```

**WRMR vs WRM comparison:**

| | `WRM` / `WRI` | `WRMR` |
|---|---|---|
| Checks writable bits stored | Yes | Yes |
| Checks non-writable bits unchanged | No | **Yes** |
| Reads original value before write | No | **Yes** |
| Use when | You only care that writable bits took effect | You need to confirm no side-effects on RO/status bits |

---

## 29. Infinite Polling Macros (POLL / POLLI)

`PI_<BUS>_POLL<N>` and `PI_<BUS>_POLLI<N>` poll a register until a condition
is met, with no maximum attempt count.  They print INFO messages before and
after the poll loop.  For polling WITH a max-attempts limit, use `WAIT_RE`
and `WAIT_REM`.

### `PI_<BUS>_POLL<N>(address, expect_data)`

Poll until `actual == expect_data`.  No timeout.

```c
/* Wait indefinitely for PLL lock */
PI_APB_POLL32(PLL_STATUS, 0x00000001u);
```

### `PI_<BUS>_POLLI<N>(address, expect_data, compare_mask)`

Poll until `(actual & compare_mask) == (expect_data & compare_mask)`.

```c
/* Wait indefinitely for bits [2:0] of IRQ_STATUS to be 0b111 */
PI_APB_POLLI32(IRQ_STATUS, 0x00000007u, 0x00000007u);
```

> **WARNING:** POLL and POLLI loop forever if the condition is never met.
> Ensure a SV watchdog timer or `$finish` on timeout is configured.

---

## 30. Barrier Macros

Barriers synchronise multiple independent threads (e.g., multiple CPUs or
testbench components).  The SV communication slave implements the counting
and release logic.

### `PI_BARR_SET_THRESH(barrier_number, threshold)`

Set the number of threads that must rendezvous before all are released.

### `PI_BARR_WAIT(barrier_number)`

Arrive at the barrier and block until `threshold` callers have arrived.

```c
/* Thread 0 */
PI_BARR_SET_THRESH(0, 4u);   /* 4 threads must meet */
PI_BARR_WAIT(0);             /* blocks until all 4 arrive */
/* all threads resume here simultaneously */
```

Barrier indices 0..63 are supported (64 barriers total).  Each barrier's
threshold persists until changed.  Writing threshold=0 releases all waiters
immediately.

---

## 31. Timing Delay Macros

`PI_DELAY_FS/PS/NS/US/MS/S(value)` delay the caller by **at least** the
requested length of time.

```c
PI_DELAY_NS(100);   /* delay at least 100 nanoseconds */
PI_DELAY_US(50);    /* delay at least 50 microseconds  */
PI_DELAY_MS(1);     /* delay at least 1 millisecond    */
```

The default implementation is a crude busy-wait loop.  For accurate timing,
override `pi__delay_fs()` with a platform-specific implementation (hardware
timer, ISS cycle counter, or testbench communication register).

---

## 32. Random-Number Macros

### `PI_RAND_GET<N>(&value)`

Get N bits of uniform random data into `value`.

```c
uint32_t seed;
PI_RAND_GET32(seed);
```

### `PI_RAND_RANGE<N>(&value, low, high)`

Get a uniform random value in `[low, high]`.  If `low > high` the bounds
are silently swapped.

```c
uint16_t delay;
PI_RAND_RANGE16(delay, 10u, 100u);   /* delay ∈ [10, 100] */
```

The default implementation uses C library `rand()`.  Override `pi__rand_impl()`
for a hardware TRNG, deterministic LFSR, or testbench-provided random source.

---

## 33. Pragma and Cast Macros

### `REG8/16/32/64(value)` — Convert an integer address to an MMIO location

```c
#define UART_BASE 0x40001000u
PI_APB_RE32(REG32(UART_BASE + 0x00), 0x00000003u);
PI_APB_W32( REG32(UART_BASE + 0x04), 0x000000A0u);
```

### `OFFSET8/16/32/64(location, byte_offset)` — Byte-offset addressing

```c
#define UART  REG32(0x40001000)
RE8( OFFSET8 (UART, 0), 0x78);   /* read byte 0 */
RE16(OFFSET16(UART, 2), 0x1234); /* read bytes 2-3 */
```

### `CAST(type, value)` — Simple type cast (value resize)

### `RECAST(type, arg)` — Type recast / type punning

### `VRCAST(type, arg)` — Volatile type recast (for MMIO)

### `PI_NULL` — Null pointer constant

---

## 34. Sequence-Launching Macros

`PI_SEQUENCE_SEND` and `PI_SEQUENCE_DO` launch UVM sequences from C code.
They require a UVM harness with a sequence bridge — without one, they emit
a warning and do nothing.

```c
PI_SEQUENCE_SEND("*.m_agent.m_sequencer", "my_seq_item");
PI_SEQUENCE_DO  ("*.m_agent.m_sequencer", "my_seq");
```

---

## 35. Messaging Reference  --  All Variants

The messaging API provides six severity levels in four form-factor families:

### Simple messaging (existing)
| Macro | Arguments |
|---|---|
| `PI_DEBUG(src, msg)` through `PI_FATAL(src, msg)` | source, message |

### ID-prefixed messaging (new)
| Macro | Arguments |
|---|---|
| `PI_ID_DEBUG(id, msg)` through `PI_ID_FATAL(id, msg)` | id, message |

### Value-appending messaging (new)
| Macro | Arguments |
|---|---|
| `PI_DEBUG8(msg, val)` through `PI_DEBUG64(msg, val)` | message, value |
| `PI_TRACE8` .. `PI_TRACE64`, `PI_INFO8` .. `PI_INFO64` | |
| `PI_WARN8` .. `PI_WARN64`, `PI_ERROR8` .. `PI_ERROR64` | |
| `PI_FATAL8` .. `PI_FATAL64` | |

### Address-appending messaging (new)
| Macro | Arguments |
|---|---|
| `PI_DEBUGADDR(msg, addr)` through `PI_FATALADDR(msg, addr)` | message, address |

### String-appending messaging (new)
| Macro | Arguments |
|---|---|
| `PI_DEBUGSTR(msg, comment)` through `PI_FATALSTR(msg, comment)` | message, comment |

### ID + value combinations (new)
| Macro | Arguments |
|---|---|
| `PI_ID_DEBUG8(id, msg, val)` through `PI_ID_FATAL64(id, msg, val)` | id, message, value |
| `PI_ID_DEBUGADDR(id, msg, addr)` through `PI_ID_FATALADDR(id, msg, addr)` | id, message, address |
| `PI_ID_DEBUGSTR(id, msg, comment)` through `PI_ID_FATALSTR(id, msg, comment)` | id, message, comment |

### Value display macros (existing)
| Macro | Arguments |
|---|---|
| `PI_SHOW8/16/32/64/A(src, label, value)` | source, label, value |

ERROR and FATAL variants of all form-factor families increment the error
counter and terminate the simulation respectively, matching the behavior of
the base `PI_ERROR` and `PI_FATAL` macros.

### Extended Types

| Type | C equivalent | Use |
|---|---|---|
| `str_t` | `const char*` | Message and identifier strings |
| `addr_t` | `uintptr_t` | Address values (alias for pi_addr_t) |
| `uint_t` / `int_t` | `unsigned int` / `signed int` | Machine-width counters |
| `pi_comm_t` | `uint32_t` | Communication resource indices |
| `pi_time_t` | `int32_t` | Delay / timestamp values |
| `float32_t` / `float64_t` | `float` / `double` | Floating-point values |
| `vfloat32_t` / `vfloat64_t` | `volatile float` / `volatile double` | Volatile FP registers |
| `vuint_t` / `vint_t` | `volatile unsigned int` / `volatile signed int` | Volatile machine-width |
| `float16_t` | `uint16_t` | Half-precision float (placeholder) |
| `fract8_t`..`accum32_t` | various | Fixed-point types (placeholder) |
