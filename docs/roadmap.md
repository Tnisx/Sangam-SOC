# Sangam-SoC: RV64I + M1-Style Unified CPU/GPU Roadmap (to Jun 2027)

Goal: an RV64I 5-stage pipelined CPU ready for 6-person team parallelization by Jan 2027 (verified by Mar 21, 2027), followed by L1 caches, shared `valid`/`ready` bus arbiter, and M1-style zero-copy unified CPU+GPU memory on Basys 3 (`xc7a35tcpg236-1`) by Jun 20, 2027.

## Target Architecture (Final System on Basys 3)

```text
  [CPU IF: L1 I-Cache]  ──(on miss)──┐
  [CPU MEM: L1 D-Cache] ──(on miss)──┼──► [ Bus Arbiter ] ──► Port A (128 KiB unified_mem)
  [GPU Core]            ─────────────┘       (1 winner/cycle)

  [VGA Upscaler (2x/4x)] ───────────────────────────────────► Port B (128 KiB unified_mem)
```

### Basys 3 (`xc7a35t`, 50 BRAM36 / 225 KiB total) Memory Budget
- **Unified RAM (`unified_mem`, 128 KiB = 32 BRAM36, `DATA_W = 64`):**
  - `0x00000 – 0x07FFF` (**32 KiB**): `.text` — Instructions (hardware write-protected via `d_addr >= TEXT_END`)
  - `0x08000 – 0x0FFFF` (**32 KiB**): `.data` / Stack / GPU command & vertex buffers
  - `0x10000 – 0x1FFFF` (**64 KiB**): Shared GPU framebuffer / textures (e.g., `160×120` or `320×200` 8-bit, upscaled 2×/4× to `640×480` VGA)
- **Remaining ~18 BRAM36 (~81 KiB):** CPU L1 I-Cache, L1 D-Cache, and GPU line/command FIFOs.

## Phases

| Dates | Weeks | Goal | Exit Criterion |
|---|---|---|---|
| Nov 20 – Dec 12 | 3 | RV32I baseline & spec prep: Verilator/Icarus/Vivado flow, `XLEN` parameterization started, `unified_mem` spec | Baseline RV32I tests pass; `unified_mem` & RV64I specs frozen |
| Dec 13 – Dec 31 | 2.5 | **Pre-Jan Baseline (You, Solo):** Implement dual-port `unified_mem` (`DATA_W=64`, fixed `TEXT_END` write-protect), complete RV64I single-cycle (`imm_gen`, W-ops, 6-bit shifts, `LD`/`LWU`/`SD`), freeze `valid`/`ready` bus interface & repo guidelines for 6-person onboarding | RV64I single-cycle passes basic RV64I + RV32I tests; team-ready repo |
| Jan 1 – Feb 14 | 6.5 | **Phase 1 — Parallel Core & Subsystems (6-Person Kickoff):** 5-stage pipeline (`IF/ID/EX/MEM/WB`, forwarding, `stall` freeze, EX branch flush, synchronous BRAM); `riscv-tests` (`rv64ui`) + Spike trace harness + CI; `valid`/`ready` bus arbiter + `addr_decode` + UART MMIO; GPU ISA & simulator in `gpu/`; Basys 3 constraints & standalone VGA 2×/4× upscaler test pattern | `rv64ui` passes on pipeline & matches Spike; GPU sim & VGA test pattern run |
| Feb 15 – Mar 21 | 5 | **Phase 2 — Traps, Firmware & RV64I Release:** Precise exceptions (`ecall`/`ebreak`/`mret`, misaligned/access faults), `rv64mi`; C runtime & linker script (`.text`/`.data`/framebuffer map), "Hello Sangam" over UART on Basys 3; Vivado/Yosys timing & utilization closure | `rv64mi` passes; C prints over UART on Basys 3; tag `v0.2-rv64i` |
| Mar 22 – May 2 | 6 | **Phase 3 — L1 Caches, M-Ext & GPU RTL:** L1 I-Cache + L1 D-Cache (90%+ CPU hits stay off shared RAM) + RV64M extension; GPU RTL core on `valid`/`ready` bus; unified bus arbitration stress tests | CPU+caches pass `rv64ui`; GPU RTL passes standalone & bus sim |
| May 3 – Jun 20 | 7 | **Phase 4 — M1-Style Unified CPU+GPU Integration & Basys 3 Hardening:** Wire `[L1 I-Cache miss, L1 D-Cache miss, GPU]` → Bus Arbiter → `unified_mem` Port A and VGA 2×/4× Upscaler → Port B; zero-copy pointer-passing CPU+GPU demo on Basys 3; full regression, CPI/bandwidth benchmarks & docs | CPU writes buffer in unified RAM, GPU renders from same pointer to live VGA; tag `v0.3-unified-gpu` |

## Team Split (6 Members, Starting Jan 1)

- **Project Lead & Pipeline Lead (You):** Overall SoC architecture, interface freeze, PR/merge ownership, 5-stage RV64I CPU pipeline (`IF/ID/EX/MEM/WB`, forwarding, hazard/`stall` logic, traps)
- **Verification & CI Lead:** `riscv-tests` (`rv64ui`/`rv64mi`), Spike golden-trace comparison, Verilator/XSim CI regression, CPI & bus benchmarks
- **Memory & Cache Lead:** `unified_mem` (128 KiB BRAM), L1 I-Cache & L1 D-Cache, RV64M extension, Basys 3 BRAM budget & timing closure
- **Bus & Peripherals Lead:** `valid`/`ready` shared bus & arbiter, `addr_decode`, UART TX/RX MMIO, hex/UART bootloader
- **GPU Core Lead:** GPU ISA spec, functional simulator in `gpu/`, GPU RTL core on the `valid`/`ready` bus
- **Display, Software & FPGA Lead:** Basys 3 (`xc7a35t`) constraints/bring-up, VGA 2×/4× scanout controller on Port B, C linker scripts/runtime, zero-copy CPU+GPU demos
