# Sangam-SoC

An RV64I (`XLEN=64`) RISC-V SoC targeting a 5-stage pipelined processor, L1 caches, and an M1-style zero-copy unified CPU/GPU memory on Digilent Basys 3 (`xc7a35tcpg236-1`).

## Current Status (`main` Branch)

**Implemented**
- **RV64I Datapath (`XLEN=64`):**
  - [alu.sv](rtl/core/alu.sv): 64-bit arithmetic/logic, 6-bit shift amounts (`$clog2(XLEN)`), and RV64I `*W` 32-bit operations (`ADDW`, `SUBW`, `SLLW`, `SRLW`, `SRAW`, `ADDIW`, `SLLIW`, `SRLIW`, `SRAIW`) with bit-31 sign extension
  - [imm_gen.sv](rtl/core/imm_gen.sv): 64-bit sign-extension across I, S, B, U (`LUI`/`AUIPC`), and J immediate formats
  - [control_unit.sv](rtl/core/control_unit.sv): Full RV64I decode including `OP-32` (`7'b0111011`), `OP-IMM-32` (`7'b0011011`), `LD`/`LWU`/`SD`, and `SYSTEM`/Zicsr
  - [lsu.sv](rtl/core/lsu.sv): Byte-lane shifting, `d_wstrb` generation (`SB`/`SH`/`SW`/`SD`), and signed/unsigned load extension (`LB`/`LBU`/`LH`/`LHU`/`LW`/`LWU`/`LD`)
  - [regfile.sv](rtl/core/regfile.sv), [pc_reg.sv](rtl/core/pc_reg.sv), [branch_man.sv](rtl/core/branch_man.sv): `XLEN`-parameterized 32×64-bit register file, PC register, and branch comparator
  - [csr.sv](rtl/core/csr.sv): Zicsr (`csrrw`, `csrrs`, `csrrc` and immediate variants) and basic M-mode trap support (`ecall`, `ebreak`, `mret`) with `mstatus`, `mtvec`, `mscratch`, `mepc`, `mcause`, `mtval`
- **Unified Memory ([unified_mem.sv](rtl/mem/unified_mem.sv)):**
  - 128 KiB dual-port RAM (`DATA_W=64`, `MEM_BYTES=131072`) with byte write strobes (`d_wstrb`), synchronous `always_ff` reads on Port A (instruction fetch) and Port B (data) for Artix-7 BRAM36 inference, and hardware `.text` write-protection below `TEXT_END = 0x8000`

**Verification**
- **Official `riscv-tests` (`rv64ui-p-*`) on `sim/single-cycle-rv64i`:** **54 / 55** passed under Verilator (`rv64ui-p-ma_data` fails at `testnum=9` because misaligned load/store trap handling / split access is not yet implemented)
- **RV64I unit suite (`tb/tb_rv64i.sv`):** **28 / 28** checks passed at `XLEN=64`
- **RV64I end-to-end test (`tb/tb_rv64i_top.sv` on `sim/single-cycle-rv64i`):** **10 / 10** checks passed
- **Sum 1..20 (`tb/tb_sum.sv` on `sim/single-cycle-rv64i`):** `PASS` (`x8 = 210`)
- **Verilator lint (`main`):** `verilator --lint-only -Wall -Wno-UNUSEDSIGNAL` passes with 0 errors (`make lint` only flags expected `UNUSEDSIGNAL` on unused `if_addr` bits in `unified_mem.sv`)
- **Vivado 2026.1 Basys 3 synthesis (`make vivado-synth` on `main`):** Passes on `xc7a35tcpg236-1` with **0 errors / 0 critical warnings**; full reports saved in [vivado/reports/](vivado/reports/)

**Branches**
- **`main`:** Basys 3 hardware target with synchronous `always_ff` reads in `unified_mem.sv` (for Artix-7 Block RAM inference and the upcoming 5-stage pipeline).
- **`sim/single-cycle-rv64i`:** Uses combinational-read `unified_mem.sv` and `+HEX` loading (`scripts/run_rv64ui.py`) for single-cycle ISA & `rv64ui` regression testing.

**In Progress / Next Steps**
- 5-stage RV64I pipeline (`IF/ID/EX/MEM/WB`, forwarding, load-use/hazard stall, branch flush) matching synchronous BRAM timing
- `rv64mi` trap compliance (misaligned access traps, illegal instruction traps, `misa`/`mhartid`/`mcycle`/`minstret`)
- `valid`/`ready` shared bus arbiter, `addr_decode`, UART MMIO + C runtime on Basys 3
- L1 I-Cache / D-Cache, RV64M extension, GPU RTL core, and VGA 2×/4× scanout

## Vivado Synthesis Baseline (Pre-Jan Baseline — `xc7a35tcpg236-1`)

Batch synthesis (`make vivado-synth` running [vivado/synth.tcl](vivado/synth.tcl)) targets the Digilent Basys 3 (`xc7a35tcpg236-1`) with a 100 MHz (`10.000 ns`) clock constraint on `clk`.

### Resource & Power Summary

| Resource / Metric | Used | Available | Util % | Source Report |
|---|---:|---:|---:|---|
| **Slice LUTs** (all Logic) | 3,694 | 20,800 | 17.76% | [utilization.rpt](vivado/reports/utilization.rpt) |
| **Slice Registers (FFs)** | 2,388 | 41,600 | 5.74% | [utilization.rpt](vivado/reports/utilization.rpt) |
| **Latches** | 0 | 41,600 | 0.00% | [utilization.rpt](vivado/reports/utilization.rpt) |
| **Block RAM (`RAMB36E1`)** | 32 | 50 | 64.00% | [ram_utilization.rpt](vivado/reports/ram_utilization.rpt) |
| **DSPs** | 0 | 90 | 0.00% | [utilization.rpt](vivado/reports/utilization.rpt) |
| **Bonded IOBs** | 130 | 106 | 122.64% | [utilization.rpt](vivado/reports/utilization.rpt) |
| **Vectorless Power @ 100 MHz** | 0.440 W | — | — | [power.rpt](vivado/reports/power.rpt) |

- **BRAM Budget Fit:** `unified_mem` infers **32 / 50** `RAMB36E1` blocks (100% Block RAM, 0 LUTRAM), leaving **18 `RAMB36E1`** tiles free for Phase 3 L1 I/D caches and GPU line/command FIFOs per [docs/roadmap.md](docs/roadmap.md).
- **Power Breakdown:** `0.368 W` dynamic (`0.131 W` Block RAM, `0.100 W` I/O, `0.062 W` Slice Logic, `0.061 W` Signals, `0.012 W` Clocks) + `0.073 W` device static (`27.2 °C` junction temp).

### Post-Synthesis Timing Baseline (100 MHz / `10.000 ns` Target)

- **WNS (Setup):** `-8.093 ns` (`2,609 / 5,806` failing endpoints, `TNS = -10,199.251 ns`) — implied post-synth **$F_{\max} \approx 55.3\text{ MHz}$** ([timing_summary.rpt](vivado/reports/timing_summary.rpt))
- **WHS (Hold) / WPWS:** `+0.176 ns` / `+4.500 ns` (`0` failing endpoints)
- **Critical Path (`37` logic levels):** `topum/ram_reg_4_1/CLKBWRCLK` (`RAMB36E1` fetch) → decode → `regfile` mux → 64-bit ALU/branch compare → PC adder → `toppc/pc_reg[61]/D` ([timing_paths.rpt](vivado/reports/timing_paths.rpt)). This single-cycle combinational depth is expected for the Pre-Jan Baseline and will be broken up by the **Phase 1** 5-stage pipeline (`IF/ID/EX/MEM/WB`) and closed in **Phase 2** timing closure.

### Synthesis Findings Tracked for Phase 1–2

1. **I/O Pin Overflow (`IOCNT-1`: 130 / 106 IOBs, plus `NSTD-1` / `UCIO-1`):** Exposing full 64-bit `pc_debug[63:0]` and `result_debug[63:0]` exceeds the 106 user IOBs on `xc7a35tcpg236-1` and lacks pin/IOSTANDARD `.xdc` constraints ([drc.rpt](vivado/reports/drc.rpt)). Planned fix: replace wide debug ports with UART MMIO / narrowed debug outputs and add Basys 3 `.xdc` constraints in Phase 1–2.
2. **BRAM Byte-Wide Write Enable (`Synth 8-6841` / `SYNTH-15`, `SYNTH-6`):** `16384 × 64` `unified_mem` maps to `32 × (16384 × 2)` `RAMB36E1` primitives (`addr_width = 14 > 12`), disabling native BRAM byte-write enables and omitting optional `DOA_REG`/`DOB_REG` output registers ([methodology.rpt](vivado/reports/methodology.rpt)). Planned fix: evaluate `(* ram_decomp = "power" *)` or `≤ 4K`-deep BRAM banking in Phase 1–2.
3. **Unused `if_addr` Bits (`Synth 8-7129`):** `if_addr[63:17]` and `if_addr[1:0]` are unconnected in `unified_mem.sv`, which is expected for 128 KiB word-aligned instruction fetches.

## Repository Structure

```
.
├── rtl/
│   ├── include/
│   │   └── cpu_defs.svh       # XLEN knob, alu_op_t, ctrl_t
│   ├── core/
│   │   ├── top.sv             # Top-level datapath wiring core, LSU, and unified_mem
│   │   ├── pc_reg.sv
│   │   ├── control_unit.sv
│   │   ├── imm_gen.sv
│   │   ├── regfile.sv
│   │   ├── alu.sv
│   │   ├── branch_man.sv
│   │   ├── lsu.sv
│   │   └── csr.sv
│   ├── mem/
│   │   └── unified_mem.sv     # 128 KiB dual-port 64-bit unified RAM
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
# Verilator lint on main (0 errors; add -Wno-UNUSEDSIGNAL for unused if_addr bits)
make lint
verilator --lint-only -Wall -Wno-UNUSEDSIGNAL -Irtl/include \
  rtl/core/pc_reg.sv rtl/core/control_unit.sv rtl/core/imm_gen.sv \
  rtl/core/regfile.sv rtl/core/alu.sv rtl/core/branch_man.sv \
  rtl/core/csr.sv rtl/core/lsu.sv rtl/core/top.sv rtl/mem/unified_mem.sv --top-module top

# RV64I unit testbench (Verilator)
verilator --binary -Wno-TIMESCALEMOD -Wno-UNUSEDSIGNAL -Irtl/include \
  rtl/core/control_unit.sv rtl/core/imm_gen.sv rtl/core/alu.sv \
  rtl/core/branch_man.sv rtl/core/lsu.sv rtl/core/csr.sv tb/tb_rv64i.sv \
  --top-module tb_rv64i -Mdir sim/obj_rv64i -o sim_rv64i && ./sim/obj_rv64i/sim_rv64i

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
