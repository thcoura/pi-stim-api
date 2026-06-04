# pi-stim-api

**Portable C ↔ SystemVerilog stimulus and checking for register-level IP verification — memory-mapped, no DPI-C.**

`pi-stim-api` lets you write your test stimulus in plain C and drive a
SystemVerilog testbench through ordinary memory-mapped register accesses. The
*same* C source runs unchanged in RTL simulation, on emulation, and on FPGA /
silicon bring-up — there is no DPI-C, no simulator-specific glue, and no
shared-library linking step.

> **PI** stands for **Programmable Interface**. Every public symbol uses the
> `PI_` namespace.

---

## Why no DPI-C?

Blocking DPI-C task semantics differ across simulators and are simply
unavailable when the C runs on an instruction-set simulator or real CPU.
Instead, all C ↔ SV communication is volatile reads/writes to a small
**communication slave** (`pi_comm_slave.sv`) mapped at `PI_COMM_BASE`. The same
mechanism carries flags, triggers, mailboxes, and barriers. One C binary, every
platform.

---

## Features

- **Register-access macros** for read / write / read-modify-write / polling /
  bit-ops / range-checks, in 8/16/32/64-bit widths, across multiple on-chip bus
  protocols.
- **Write-and-Check (WCK)** monitors do the data comparison *in SV*, on the bus
  wire, so they catch X/Z that a C-side compare would silently collapse.
- **Original SV protocol checkers** for each bus (handshake, ordering, burst,
  response, X-propagation, deadlock, …).
- **Clock & reset checker** (`pi_clkrst_checker`) — X/Z, stuck clock, frequency
  / glitch policing, reset pulse width, power-on-reset.
- **Memory-mapped sync primitives** — flags, triggers, mailboxes, barriers.
- **Severity-based messaging** with value / address / string / ID variants and a
  single merged error count surfaced back to C at shutdown.
- **Pick-and-choose by bus**: a design can have several instances of one
  protocol and none of another — unused buses add zero compile overhead.
- **Gate-level switch**: one define drops all interface-attached checking while
  keeping the C ↔ SV channel alive.

---

## Repository layout

```
pi-stim-api/
├── c/                       # C headers — include only pi_capi.h
├── sv/                      # SV checkers, monitors, comm slave, interfaces, conns
├── ip_specific/             # templates you copy/edit per DUT
│   ├── pi_comm_cfg.h        # PI_COMM_BASE + channel indices (C)
│   ├── pi_comm_cfg_pkg.sv   # same, SV-side mirror
│   ├── pi_bus_includes.svh  # one include; selects buses via PI_USE_*
│   ├── ip_example_conns.sv  # AHB + APB connection template
│   ├── ip_example_axi4s_conns.sv
│   └── ip_example_ace_conns.sv
└── PI_CAPI_USERGUIDE.md     # full user guide (read this)
```

> Keep project-specific connection files (real DUT hierarchy/signal names) and
> any proprietary reference material **out of this public repository**.

---

## Quick start

### C side

Add `c/` to your include path. In **exactly one** `.c` file, define
`PI_CAPI_IMPLEMENTATION` before the includes; always include your config header
first so `PI_COMM_BASE` is known:

```c
#define PI_CAPI_IMPLEMENTATION
#include "ip_specific/pi_comm_cfg.h"
#include "pi_capi.h"

int main(void) {
    PI_INFO("smoke", "configuring DUT");
    PI_APB_W32(UART_CR, 0x3u);          /* write a register            */
    PI_APB_WCK32(UART_CR, 0x3u);        /* write + SV-side readback check */
    PI_APB_WAIT_RE32(UART_SR, 0x1u, 1000); /* poll until ready          */
    return 0;
}
```

### SV side

Select your buses and pull in only what you need, then wire each bus to a
connection module:

```systemverilog
`define PI_USE_AHB 1
`define PI_USE_APB 1
`include "pi_bus_includes.svh"

// communication slave (exactly one per testbench)
pi_tb_top u_pi_tb ( .PCLK(clk), .PRESETn(rstn), /* ...comm bus... */ );

// one interface + one conn per DUT bus instance
pi_apb_if #(.ADDR_WDTH(16), .DATA_WDTH(32)) apb_if (.PCLK(clk), .PRESETn(rstn));
// ... assign apb_if.* = dut.* ...
pi_apb_conn #(.BUS_INSTANCE("APB_REGS")) u_apb (.if(apb_if));
```

See `ip_specific/ip_example_conns.sv` and **PI_CAPI_USERGUIDE.md** for the full
pattern, including multi-instance and zero-instance setups.

---

## Supported buses

| Tag | Bus |
|---|---|
| `AHB` | High-performance on-chip bus |
| `APB` | Low-power peripheral bus |
| `AXI` | Extensible interface, v3 |
| `AXI4` | Extensible interface, v4 |
| `AXI4S` | Streaming interface |
| `ACE` | Cache-coherency extensions |

*Protocol acronyms are used only to describe the bus types this kit checks.*

---

## Compile-time switches

| Define | Side | Effect |
|---|---|---|
| `PI_CAPI_IMPLEMENTATION` | C | Emit kit function bodies; set in exactly one `.c` file |
| `PI_USE_AHB/APB/AXI4/AXI4S/ACE` | SV | Select which bus files are compiled |
| `DISABLE_INTERFACE_CHECK` | SV | Compile out all checkers/monitors/interfaces/conns (gate-level); comm slave stays |
| `PI_ENABLE_LIVENESS` | SV | Activate the unbounded liveness properties (off by default) |

---

## Documentation

The complete reference — every macro, every checker message (with example
commands and verbatim output), the address map, and the connection patterns —
is in **[PI_CAPI_USERGUIDE.md](PI_CAPI_USERGUIDE.md)**.

---

## License

Licensed under the Apache License, Version 2.0 — see [LICENSE](LICENSE).

### What this means (plain-English overview)

| ✅ You may | ⚠ You must | 🚫 Not granted |
|---|---|---|
| Use it commercially | Include the license & copyright notice | Trademark rights (the names/logos aren't licensed) |
| Modify the source | State the significant changes you made | Warranty (provided "as is") |
| Distribute it (source or binary) | Keep existing copyright/patent/attribution notices | Liability (the authors aren't liable for damages) |
| Use it privately / internally | Pass on the `NOTICE` file's attributions, if any | |
| Use it in closed-source / proprietary products | | |
| Rely on the contributors' **patent grant** | | |

In short: do almost anything — including using it in proprietary, commercial
products — as long as you **keep the license notice and copyright**, **say what
you changed**, and accept there's **no warranty**. A built-in patent grant
protects you from contributors' patents (and is revoked only if you sue over
patents in the work).

> This table is a convenience summary, not legal advice. The full
> [LICENSE](LICENSE) text is the only authoritative version.

```
Copyright 2026 thcoura

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0
```
