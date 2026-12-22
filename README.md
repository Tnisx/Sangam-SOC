# Sangam-SoC

An RV64I (`XLEN=64`) RISC-V SoC targeting a 5-stage pipelined processor, L1 caches, and an M1-style zero-copy unified CPU/GPU memory on Digilent Basys 3 (`xc7a35tcpg236-1`).

## Current Status (`main` Branch)

**Implemented**
- **5-Stage Pipelined RV64I Core (`XLEN=64`, `IF → ID → EX → MEM → WB`):**
  - Pipeline registers (`if_id`, `id_ex`, `ex_mem`, `mem_wb` with `.valid` bits) in [cpu_defs.svh](rtl/include/cpu_defs.svh) and [top.sv](rtl/core/top.sv)
  - **Data Forwarding & Bypass:** WB → ID bypass inside [regfile.sv](rtl/core/regfile.sv) (reset removed so Vivado infers `RAM32M` distributed RAM instead of 2,048 FFs), plus EX/MEM → EX (guarded by `!ex_mem.mem_to_reg`) and MEM/WB → EX forwarding in [top.sv](rtl/core/top.sv)
  - **Hazard Unit ([hazard_unit.sv](rtl/core/hazard_unit.sv)):** Load-use stall detection (freezes `pc`, `if_en`, and `if_id` while injecting a bubble into `id_ex`) and EX-stage redirect flushes (`jal`, `jalr`, taken branches, `ecall`, `ebreak`, `mret`) with `ex_redirect` priority
- **RV64I Datapath (`XLEN=64`):**
  - [alu.sv](rtl/core/alu.sv): 64-bit arithmetic/logic, 6-bit shift amounts (`$clog2(XLEN)`), and RV64I `*W` 32-bit operations (`ADDW`, `SUBW`, `SLLW`, `SRLW`, `SRAW`, `ADDIW`, `SLLIW`, `SRLIW`, `SRAIW`) with bit-31 sign extension
  - [imm_gen.sv](rtl/core/imm_gen.sv): 64-bit sign-extension across I, S, B, U (`LUI`/`AUIPC`), and J immediate formats
  - [control_unit.sv](rtl/core/control_unit.sv): Full RV64I decode including `OP-32` (`7'b0111011`), `OP-IMM-32` (`7'b0011011`), `LD`/`LWU`/`SD`, and `SYSTEM`/Zicsr
  - [lsu.sv](rtl/core/lsu.sv): Split for pipelined EX/MEM timing — byte-lane shifting & `d_wstrb` generation in EX, signed/unsigned load alignment in MEM (`LB`/`LBU`/`LH`/`LHU`/`LW`/`LWU`/`LD`)
  - [regfile.sv](rtl/core/regfile.sv), [pc_reg.sv](rtl/core/pc_reg.sv), [branch_man.sv](rtl/core/branch_man.sv): `XLEN`-parameterized 32×64-bit register file, PC register with `en`, and branch comparator
  - [csr.sv](rtl/core/csr.sv): Zicsr (`csrrw`, `csrrs`, `csrrc` and immediate variants) and basic M-mode trap support (`ecall`, `ebreak`, `mret`) with `mstatus`, `mtvec`, `mscratch`, `mepc`, `mcause`, `mtval`
- **Unified Memory ([unified_mem.sv](rtl/mem/unified_mem.sv)):**
  - 128 KiB dual-port RAM (`DATA_W=64`, `MEM_BYTES=131072`) with byte write strobes (`d_wstrb`), synchronous `always_ff` reads on Port A (`if_en`-gated instruction fetch) and Port B (data) for Artix-7 BRAM36 inference, and hardware `.text` write-protection below `TEXT_END = 0x8000` (expects 64-bit packed `.hex` images; 32-bit `.hex` files can be packed 2 instructions per line with a tiny Python script)

**Verification**
- **5-Stage Pipeline (`main`):** `tb/tb_sum.sv` (`sum 1..20`) **PASS** under Verilator (`x8 = 210, x9 = 20, x19 = 20`) exercising back-to-back EX/MEM forwarding and 19 taken-branch flushes
- **Official `riscv-tests` (`rv64ui-p-*`) on `sim/single-cycle-rv64i`:** **54 / 55** passed under Verilator (`rv64ui-p-ma_data` fails at `testnum=9` because misaligned load/store trap handling / split access is not yet implemented)
- **RV64I unit suite (`tb/tb_rv64i.sv`):** **28 / 28** checks passed at `XLEN=64`
- **Verilator lint (`main`):** 0 errors in new pipeline & hazard logic (`make lint` only flags 3 pre-existing warnings: `PC` vs `pc` in `pc_reg.sv`, unused `auipc_val` in `top.sv`, unused `if_addr` bits in `unified_mem.sv`)
- **Vivado 2026.1 Basys 3 synthesis (`make vivado-synth` on `main`):** Passes on `xc7a35tcpg236-1` with **0 errors / 0 critical warnings**; full reports saved in [vivado/reports/](vivado/reports/)

**Branches**
- **`main`:** Basys 3 hardware target — **5-stage pipelined RV64I** with synchronous `always_ff` reads in `unified_mem.sv`, forwarding, and `hazard_unit.sv`.
- **`sim/single-cycle-rv64i`:** Kept as the single-cycle reference branch (combinational-read `unified_mem.sv` + `scripts/run_rv64ui.py`).

**In Progress / Next Steps**
- Port `scripts/run_rv64ui.py` / `tb/tb_rv64ui.sv` to `main` (changing `dut.rdata2` → `dut.fw_rs2` for EX-stage stores) and verify `rv64ui` on the pipeline
- Add `uses_rs1` / `uses_rs2` gating in `hazard_unit.sv` (optional optimization to eliminate rare false stalls on `LUI`/`AUIPC`/`JAL`/`OP-IMM`)
- Update legacy `tb_bubble_sort.sv` / `bubble_sort.s` (data moved above `TEXT_END = 0x8000`, done-loop check compatible with pipelined `jal`)
- `rv64mi` trap compliance, `valid`/`ready` shared bus arbiter, `addr_decode`, UART MMIO + C runtime on Basys 3
- L1 I-Cache / D-Cache, RV64M extension, GPU RTL core, and VGA 2×/4× scanout

## Vivado Synthesis Comparison (`xc7a35tcpg236-1`, 100 MHz Target)

Batch synthesis (`make vivado-synth` running [vivado/synth.tcl](vivado/synth.tcl)) targets Digilent Basys 3 (`xc7a35tcpg236-1`) with a 100 MHz (`10.000 ns`) clock constraint on `clk`.

### 3-Way Comparison: RV32I Single-Cycle vs. RV64I Single-Cycle vs. RV64I 5-Stage Pipelined

| Resource / Metric | RV32I Single-Cycle | RV64I Single-Cycle (Baseline) | RV64I 5-Stage Pipelined (`main`) |
|---|---:|---:|---:|
| **Memory Architecture** | Combinational `instr_mem` + `data_mem` | Sync BRAM `unified_mem` (128 KiB) | Sync BRAM `unified_mem` (128 KiB) |
| **Fits on Basys 3 (`xc7a35t`)?** | **NO (696% LUTs)** | **Yes** | **Yes** |
| **Slice LUTs** (total) | 144,847 (696.38%) | 3,694 (17.76%) | **2,839 (13.65%)** |
| **LUT as Logic** | 144,847 | 3,694 | 2,751 |
| **LUT as Distributed RAM** | 0 | 0 | 88 (`RAM32M`) |
| **Slice Registers (FFs)** | 33,442 (80.39%) | 2,388 (5.74%) | **888 (2.13%)** |
| **F7 / F8 Muxes** | 17,483 / 8,741 (107%) | 605 / 6 | **127 / 0** |
| **Latches** | 0 | 0 | 0 |
| **Block RAM (`RAMB36E1`)** | 0 / 50 (0.00%) | 32 / 50 (64.00%) | **32 / 50 (64.00%)** |
| **DSPs** | 0 / 90 | 0 / 90 | 0 / 90 |
| **Bonded IOBs** | 66 / 106 | 130 / 106 | 130 / 106 |
| **WNS (Setup @ 100 MHz)** | −6.109 ns | −8.093 ns | **−5.431 ns** |
| **TNS (Failing Endpoints)** | −219,381.6 ns (66,048) | −10,199.3 ns (2,609) | **−2,493.1 ns (756)** |
| **WHS (Hold) / WPWS** | +0.236 ns / +4.500 ns | +0.176 ns / +4.500 ns | +0.056 ns / +3.750 ns |
| **Implied Post-Synth $F_{\max}$** | ~62.1 MHz | ~55.3 MHz | **~64.8 MHz** |
| **Vivado Synth Time** | 10m 49s | ~1m 15s | **1m 16s** |
| **Vectorless Power @ 100 MHz** | 0.285 W *(no BRAM / unroutable)* | 0.440 W (0.368 dyn + 0.073 stat) | **0.401 W (0.328 dyn + 0.072 stat)** |

> **Why did RV32I Single-Cycle blow up to 144k LUTs and take 10+ minutes?** Its combinational `data_mem` cannot infer Artix-7 Block RAM (`RAMB36E1`), so Vivado synthesized the entire byte-addressed memory array as **33,442 flip-flops + giant LUT/MUXF7/MUXF8 trees** — nearly 7× larger than the Basys 3 FPGA! Switching to synchronous `always_ff` reads in `unified_mem.sv` cut LUTs by **51×** and FFs by **37×** while fitting **128 KiB** into `32 / 50` BRAM36 tiles.

> **Why did RV64I FFs and LUTs drop from single-cycle to pipelined?** Removing `rst` from `regfile.sv` let Vivado infer **22 `RAM32M` distributed RAM primitives (88 LUTs, 0 FFs)** for the 32×64-bit register file instead of 2,048 flip-flops and 32:1 mux trees. Even after adding all 4 pipeline registers (`487` FFs in `top`), total FFs dropped **62.8%** and LUTs dropped **23.1%**.

### Speed Benchmark: `sum 1..20` (63 dynamic instructions)

| Core | Cycles | CPI | $T_{\min} = 1/F_{\max}$ | Wall-Clock Time |
|---|---:|---:|---:|---:|
| **RV32I Single-Cycle** *(doesn't fit Basys 3)* | 63 | 1.00 | 16.109 ns | 1,014.9 ns |
| **RV64I Single-Cycle** *(Dec 15 baseline)* | 63 | 1.00 | 18.093 ns | 1,139.9 ns |
| **RV64I 5-Stage Pipelined** (`main`) | 105 | 1.67 | **15.431 ns** | 1,620.3 ns |

A tight 3-instruction loop with a taken branch every 3rd instruction is the **worst case** for a 2-cycle EX-stage branch penalty (5 cycles per 3 instructions = CPI `1.67`). On straight-line code or longer loops, the pipelined core runs near **CPI ≈ 1.0** at **64.8 MHz** (**~17% faster** than RV64I single-cycle right now, and even faster once the EX `alu → pc_next` critical path is optimized toward 100 MHz).

### Hierarchical Utilization (RV64I 5-Stage Pipelined — [utilization_hier.rpt](vivado/reports/utilization_hier.rpt))

| Instance | Module | Total LUTs | Logic LUTs | LUTRAMs | FFs | `RAMB36E1` |
|---|---|---:|---:|---:|---:|---:|
| `top` | `(top)` | 2,839 | 2,751 | 88 | 888 | 32 |
| ↳ `(top)` | pipeline regs (`if_id`–`mem_wb`) | 0 | 0 | 0 | 487 | 0 |
| ↳ `topcsr` | `csr` | 573 | 573 | 0 | 322 | 0 |
| ↳ `toppc` | `pc_reg` | 345 | 345 | 0 | 78 | 0 |
| ↳ `topreg` | `regfile` | 89 | 1 | 88 | 0 | 0 |
| ↳ `topum` | `unified_mem` | 1,796 | 1,796 | 0 | 1 | 32 |

### Post-Synthesis Timing Analysis ([timing_summary.rpt](vivado/reports/timing_summary.rpt), [timing_paths.rpt](vivado/reports/timing_paths.rpt))

- **Current Critical Path (`15.327 ns` delay: `6.348 ns` logic / `8.979 ns` routing, 34 levels):**
  `ex_mem_reg[rd][3]/C` → forwarding mux (`fw_rs1`/`fw_rs2`) → 64-bit ALU (`CARRY4=20`) → `pc_next` mux → `toppc/pc_reg[61]/D`.
- Unlike the single-cycle baseline (where the critical path began at `RAMB36E1` instruction fetch), the pipelined core's critical path is now pure **EX forwarding + 64-bit ALU/JALR → next-PC feedback**. Breaking this up (e.g., registering or simplifying the `jalr`/branch target path) is the main lever for closing 100 MHz in Phase 2.
- **BRAM Budget Fit:** `unified_mem` uses **32 / 50** `RAMB36E1` tiles (0 LUTRAM), leaving **18 `RAMB36E1`** free for Phase 3 L1 I/D caches and GPU FIFOs per [docs/roadmap.md](docs/roadmap.md).

### Synthesis Findings Tracked for Phase 1–2

1. **I/O Pin Overflow (`IOCNT-1`: 130 / 106 IOBs, plus `NSTD-1` / `UCIO-1`):** Exposing full 64-bit `pc_debug[63:0]` and `result_debug[63:0]` exceeds the 106 user IOBs on `xc7a35tcpg236-1` and lacks pin/IOSTANDARD `.xdc` constraints ([drc.rpt](vivado/reports/drc.rpt)). Planned fix: replace wide debug ports with UART MMIO / narrowed debug outputs and add Basys 3 `.xdc` constraints in Phase 1–2.
2. **BRAM Byte-Wide Write Enable (`Synth 8-6841` / `SYNTH-15`, `SYNTH-6`):** `16384 × 64` `unified_mem` maps to `32 × (16384 × 2)` `RAMB36E1` primitives (`addr_width = 14 > 12`), disabling native BRAM byte-write enables and omitting optional `DOA_REG`/`DOB_REG` output registers ([methodology.rpt](vivado/reports/methodology.rpt)). Planned fix: evaluate `(* ram_decomp = "power" *)` or `≤ 4K`-deep BRAM banking in Phase 1–2.
3. **Unused `if_addr` Bits (`Synth 8-7129`):** `if_addr[63:17]` and `if_addr[1:0]` are unconnected in `unified_mem.sv`, which is expected for 128 KiB word-aligned instruction fetches.

## Repository Structure

```
.
├── rtl/
│   ├── include/
│   │   └── cpu_defs.svh       # XLEN knob, alu_op_t, ctrl_t, pipeline register structs
│   ├── core/
│   │   ├── top.sv             # Top-level 5-stage pipeline wiring core, LSU, forwarding, hazard_unit
│   │   ├── pc_reg.sv          # PC register with stall enable
│   │   ├── control_unit.sv
│   │   ├── imm_gen.sv
│   │   ├── regfile.sv         # 32x64 regfile with WB->ID bypass (RAM32M inference)
│   │   ├── alu.sv
│   │   ├── branch_man.sv
│   │   ├── lsu.sv             # EX store request + MEM load alignment
│   │   ├── hazard_unit.sv     # Load-use stall + EX redirect flush logic
│   │   └── csr.sv
│   ├── mem/
│   │   └── unified_mem.sv     # 128 KiB dual-port 64-bit synchronous BRAM unified RAM
│   └── periph/
│       └── uart_sim.sv        # Console UART for simulation
├── tb/
│   ├── tb_rv64i.sv            # Self-checking RV64I module suite
│   ├── tb_alu.sv
│   ├── tb_regfile.sv
│   ├── tb_print.sv
│   ├── tb_sum.sv
│   ├── tb_fibonacci.sv
│   └── tb_bubble_sort.sv
├── programs/                  # Assembly sources (.s) and .hex images
├── vivado/
│   ├── synth.tcl              # Basys 3 batch synthesis & reporting script
│   └── reports/               # Post-synthesis utilization, BRAM, timing, DRC, power reports
├── docs/
│   ├── roadmap.md
│   └── sangam-rv64i-pipeline-roadmap.md.pdf
├── gpu/
│   └── README.md
└── Makefile
```

## Memory Map (Basys 3 128 KiB Unified RAM)

| Address Range | Size | Purpose |
|---|---|---|
| `0x00000 – 0x07FFF` | 32 KiB | `.text` — Instructions (hardware write-protected via `d_addr >= TEXT_END`) |
| `0x08000 – 0x0FFFF` | 32 KiB | `.data` / Stack / GPU command & vertex buffers |
| `0x10000 – 0x1FFFF` | 64 KiB | Shared GPU framebuffer / textures |

## Build, Lint & Test Commands

```bash
# Verilator lint on main (0 errors)
make lint
verilator --lint-only -Wall -Wno-UNUSEDSIGNAL -Wno-SIMILARNAME -Irtl/include \
  rtl/core/pc_reg.sv rtl/core/control_unit.sv rtl/core/imm_gen.sv \
  rtl/core/regfile.sv rtl/core/alu.sv rtl/core/branch_man.sv \
  rtl/core/csr.sv rtl/core/lsu.sv rtl/core/hazard_unit.sv \
  rtl/core/top.sv rtl/mem/unified_mem.sv --top-module top

# Pipelined RV64I sum 1..20 verification (Verilator)
verilator --binary --timing -Wno-fatal -Irtl/include \
  rtl/core/pc_reg.sv rtl/core/control_unit.sv rtl/core/imm_gen.sv \
  rtl/core/regfile.sv rtl/core/alu.sv rtl/core/branch_man.sv \
  rtl/core/csr.sv rtl/core/lsu.sv rtl/core/hazard_unit.sv \
  rtl/core/top.sv rtl/mem/unified_mem.sv tb/tb_sum.sv \
  --top-module tb_sum -Mdir sim/obj_pipe_sum -o sim_sum && ./sim/obj_pipe_sum/sim_sum

# Official riscv-tests rv64ui-p-* suite (on branch sim/single-cycle-rv64i)
git checkout sim/single-cycle-rv64i
python3 scripts/run_rv64ui.py

# Vivado XSim & Basys 3 synthesis
make xsim-alu
make xsim-regfile
make vivado-synth
```

## Roadmap

See [docs/roadmap.md](docs/roadmap.md) for the full phase breakdown toward `v0.2-rv64i` and `v0.3-unified-gpu` on Basys 3.
