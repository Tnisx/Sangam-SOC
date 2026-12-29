# Sangam-SoC

RV64I (`XLEN=64`) RISC-V SoC targeting a 5-stage pipelined processor, L1 caches, and shared CPU/GPU unified memory on Digilent Basys 3 (`xc7a35tcpg236-1`).

## Status (`main`)

Implemented:
- 5-stage pipeline (`IF -> ID -> EX -> MEM -> WB`) in [top.sv](rtl/core/top.sv) with pipeline register structs (`if_id`, `id_ex`, `ex_mem`, `mem_wb`) in [cpu_defs.svh](rtl/include/cpu_defs.svh). PC-relative targets (`if_id.pc + imm_ext`) are precomputed in ID and registered as `id_ex.target` (reused for `AUIPC`, `JAL`, and taken branches), and a dedicated EX-stage address adder (`ex_addr = fw_rs1 + id_ex.imm_ext`) is reused for both `JALR` and `lsu`.
- Data forwarding: WB -> ID bypass in [regfile.sv](rtl/core/regfile.sv) (reset removed so Vivado infers `RAM32M` distributed RAM), plus EX/MEM -> EX (excluding loads) and MEM/WB -> EX forwarding in [top.sv](rtl/core/top.sv).
- Hazard unit ([hazard_unit.sv](rtl/core/hazard_unit.sv)): load-use stalls (holds `pc`, `if_en`, `if_id` and injects a bubble into `id_ex`) and EX-stage redirect flushes (`jal`, `jalr`, taken branches, `ecall`, `ebreak`, `mret`).
- RV64I datapath: [alu.sv](rtl/core/alu.sv) (64-bit ops, 6-bit shifts, `*W` ops; `zero` output removed), [imm_gen.sv](rtl/core/imm_gen.sv), [control_unit.sv](rtl/core/control_unit.sv), [branch_man.sv](rtl/core/branch_man.sv) (dedicated EX-stage comparator on forwarded `rs1`/`rs2`, independent of the ALU), [pc_reg.sv](rtl/core/pc_reg.sv), and [csr.sv](rtl/core/csr.sv) (Zicsr + `ecall`/`ebreak`/`mret`).
- Split LSU ([lsu.sv](rtl/core/lsu.sv)): store byte-lane shifting and `d_wstrb` in EX, load alignment/sign-extension in MEM (`LB`/`LBU`/`LH`/`LHU`/`LW`/`LWU`/`LD`).
- Unified memory ([unified_mem.sv](rtl/mem/unified_mem.sv)): 128 KiB dual-port 64-bit RAM with synchronous `always_ff` reads on Port A (`if_en`-gated) and Port B, write-protection below `TEXT_END = 0x8000`, and `$readmemh(HEX_FILE, ram, ...)`. Expects 64-bit packed `.hex` files (2 instructions per line, LSB first).

Verification:
- Official `rv64ui-p-*` (`riscv-tests`) on the 5-stage pipeline (`main`): 54/55 passed under Verilator (`rv64ui-p-ma_data` fails at `testnum=9`; misaligned load/store traps not implemented yet).
- `tb/tb_hazard.sv` (edge-case suite on `main`): 21/21 passed under Verilator (EX/MEM and MEM/WB forwarding, EX/MEM priority, WB -> ID bypass, `x0`, load-use stalls into ALU/branch/store, and `beq`/`jal`/`jalr` 2-cycle flushes).
- `sum 1..20` on the 5-stage pipeline (`main`): passes under Verilator (`x8 = 210, x9 = 20, x19 = 20`, 105 cycles).
- `tb/tb_rv64i.sv` unit suite: 28/28 passed at `XLEN=64`.
- Verilator lint (`make lint`): 0 errors (2 pre-existing warnings: `SIMILARNAME` in `pc_reg.sv`, unused `if_addr` bits in `unified_mem.sv`).
- Vivado 2026.1 synthesis (`make vivado-synth`): 0 errors, 0 critical warnings. Reports in [vivado/reports/](vivado/reports/).

Branches:
- `main`: 5-stage pipelined RV64I with synchronous BRAM `unified_mem.sv`.
- `sim/single-cycle-rv64i`: combinational-read single-cycle reference branch with `scripts/run_rv64ui.py`.

Next steps:
- Optional `uses_rs1`/`uses_rs2` gating in `hazard_unit.sv` to avoid rare false stalls on `LUI`/`AUIPC`/`JAL`/`OP-IMM`.
- Update `tb_bubble_sort.sv` / `bubble_sort.s` (move array above `TEXT_END = 0x8000`, change the 3-cycle stable PC check to work with pipelined `jal`).
- `rv64mi` traps, `valid`/`ready` bus arbiter, `addr_decode`, UART MMIO, C runtime on Basys 3.
- L1 I/D caches, RV64M, GPU RTL, VGA 2x/4x scanout.

## Vivado Synthesis (`xc7a35tcpg236-1`, 100 MHz target)

Synthesis runs via `make vivado-synth` ([vivado/synth.tcl](vivado/synth.tcl)) with a `10.000 ns` clock constraint on `clk`.

### Comparison

| Metric | RV32I Single-Cycle | RV64I Single-Cycle (Dec 15) | RV64I 5-Stage Pipelined (`main`) |
|---|---:|---:|---:|
| Memory | Combinational `instr_mem` + `data_mem` | Sync BRAM `unified_mem` (128 KiB) | Sync BRAM `unified_mem` (128 KiB) |
| Fits Basys 3 (`xc7a35t`) | No (696% LUTs) | Yes | Yes |
| Slice LUTs | 144,847 (696.38%) | 3,694 (17.76%) | 2,935 (14.11%) |
| LUT as Logic | 144,847 | 3,694 | 2,847 |
| LUT as Distributed RAM | 0 | 0 | 88 (`RAM32M`) |
| Slice FFs | 33,442 (80.39%) | 2,388 (5.74%) | 957 (2.30%) |
| F7 / F8 Muxes | 17,483 / 8,741 | 605 / 6 | 105 / 0 |
| Latches | 0 | 0 | 0 |
| Block RAM (`RAMB36E1`) | 0 / 50 | 32 / 50 (64%) | 32 / 50 (64%) |
| DSPs | 0 / 90 | 0 / 90 | 0 / 90 |
| Bonded IOBs | 66 / 106 | 130 / 106 | 130 / 106 |
| WNS @ 100 MHz | -6.109 ns | -8.093 ns | -1.054 ns |
| TNS (failing / total) | -219,381.6 ns (66,048 / 66,908) | -10,199.3 ns (2,609 / 5,806) | -64.3 ns (470 / 4,155) |
| WHS / WPWS | +0.236 ns / +4.500 ns | +0.176 ns / +4.500 ns | +0.056 ns / +3.750 ns |
| Post-synth Fmax | ~62.1 MHz | ~55.3 MHz | ~90.5 MHz |
| Synth time | 10m 49s | ~1m 15s | ~27 s |
| Power @ 100 MHz (est.) | 0.285 W (no BRAM) | 0.440 W | 0.400 W |

Notes:
- The RV32I single-cycle repo uses combinational `data_mem`, so Vivado cannot infer BRAM and maps the array to flip-flops and mux trees (144,847 LUTs, 33,442 FFs).
- Moving to synchronous BRAM in `unified_mem.sv` fits 128 KiB into 32/50 `RAMB36E1` tiles, leaving 18 tiles for caches and GPU FIFOs.
- Removing `rst` from `regfile.sv` let Vivado infer 22 `RAM32M` distributed RAMs (88 LUTs, 0 FFs) instead of 2,048 FFs + 32:1 mux trees. That is why total FFs dropped from 2,388 to 892 even with the 4 pipeline registers (491 FFs).
- Moving the branch comparator out of `alu.sv` into `branch_man.sv` (EX stage, comparing `fw_rs1`/`fw_rs2` directly) raised post-synth Fmax from **64.8 MHz → 72.4 MHz (+11.7%)** and cut TNS by **81%** (`-2,493.1 ns → -473.9 ns`).
- Splitting out a dedicated EX-stage address adder (`ex_addr = fw_rs1 + id_ex.imm_ext`, reused for both `lsu` and `JALR`) and precomputing PC-relative targets in ID (`id_ex.target <= if_id.pc + imm_ext`, reused for `AUIPC`, `JAL`, and taken branches) raised post-synth Fmax from **72.4 MHz → 90.5 MHz (+25.0%)**, dropped **279 LUTs** (`3,214 → 2,935`), and cut TNS by **86.4%** (`-473.9 ns → -64.3 ns`) in pure RTL with no synthesis flags or `keep` attributes (`+65` FFs for `id_ex.target`).

### Hierarchical Utilization (`main`, [utilization_hier.rpt](vivado/reports/utilization_hier.rpt))

| Instance | Module | Total LUTs | Logic LUTs | LUTRAMs | FFs | `RAMB36E1` |
|---|---|---:|---:|---:|---:|---:|
| `top` | `(top)` | 2,935 | 2,847 | 88 | 957 | 32 |
| `(top)` | pipeline regs | 1 | 1 | 0 | 556 | 0 |
| `topcsr` | `csr` | 1,865 | 1,865 | 0 | 322 | 0 |
| `toppc` | `pc_reg` | 289 | 289 | 0 | 78 | 0 |
| `topreg` | `regfile` | 89 | 1 | 88 | 0 | 0 |
| `topum` | `unified_mem` | 655 | 655 | 0 | 1 | 32 |

### Critical Path (`main`, [timing_paths.rpt](vivado/reports/timing_paths.rpt))

#### Progression (post-synth, `xc7a35tcpg236-1`, `10.000 ns` target)
- Pre-`branch_man`: `~64.8 MHz` (`WNS -5.431 ns`, `TNS -2,493.1 ns`, `2,839` LUTs, `888` FFs) — `ex_mem.rd` → ALU → `zero` → `pc_reg[61]` (`34` levels)
- `branch_man` moved out: `~72.4 MHz` (`WNS -3.813 ns`, `TNS -473.9 ns`, `3,214` LUTs, `892` FFs) — `id_ex.rs2[2]` → ALU → `d_inram` → `WEA[0]` (`24` levels)
- Dedicated LSU adder: `~78.9 MHz` (`WNS -2.680 ns`, `TNS -206.7 ns`, `3,033` LUTs, `897` FFs) — `ex_mem.rd` → ALU (`JALR`) → `pc_reg[61]` (`23` levels)
- `ex_addr` reused for `JALR`: `~89.0 MHz` (`WNS -1.232 ns`, `TNS -108.0 ns`, `2,992` LUTs, `896` FFs) — `ex_mem.rd` → `branch_man` → shared `pc_next` adder (`32` levels, `CARRY4=24`)
- `id_ex.target` registered in ID (current `main`): **`~90.5 MHz`** (`WNS -1.054 ns`, `TNS -64.3 ns`, `2,935` LUTs, `957` FFs)

#### Current worst path: 24 levels (`10.342 ns`, ~90.5 MHz)
Registering `id_ex.target` in ID removed the shared adder behind `branch_taken` and took `pc_reg` off the critical path completely:
- **Path:** `ex_mem_reg[rd][3]/C` → `topum/ram_reg_0_0/WEA[0]` (`24` levels, `CARRY4=16`, `4.712 ns` logic + `5.630 ns` routing)
  1. **EX forwarding select / operand mux** (`5` LUTs: `LUT5 → LUT4 → LUT6 → LUT5 → LUT2`).
  2. **Dedicated EX address adder (`ex_addr`)** (`15× CARRY4` up to upper address bits).
  3. **`unified_mem` bounds check** (`1` `LUT2` + `1` `CARRY4`) — computes `d_inram` (`d_addr < MEM_BYTES`).
  4. **BRAM write-enable gating** (`2` LUTs: `LUT4 → LUT6`) → `RAMB36E1/WEA[0]`.

### Speed Test: `sum 1..20` (63 dynamic instructions)

| Core | Cycles | CPI | Tmin (1/Fmax) | Wall time |
|---|---:|---:|---:|---:|
| RV32I Single-Cycle (does not fit Basys 3) | 63 | 1.00 | 16.109 ns | 1,014.9 ns |
| RV64I Single-Cycle (Dec 15) | 63 | 1.00 | 18.093 ns | 1,139.9 ns |
| RV64I 5-Stage Pipelined (`main`) | 105 | 1.67 | 11.054 ns | 1,160.7 ns |

`sum 1..20` is a 3-instruction loop with a taken branch every 3rd instruction, which is the worst case for a 2-cycle EX branch penalty (5 cycles per 3 instructions). On code with fewer back-to-back taken branches, the pipelined core runs closer to CPI 1.0 at 90.5 MHz.

### Open Synthesis Findings

1. `IOCNT-1`: 130/106 IOBs used because `pc_debug[63:0]` and `result_debug[63:0]` are exposed at top level, plus no `.xdc` pin constraints ([drc.rpt](vivado/reports/drc.rpt)).
2. `Synth 8-6841` / `SYNTH-15`, `SYNTH-6`: `16384 x 64` `unified_mem` maps to `32 x (16384 x 2)` `RAMB36E1` primitives, disabling native byte-write enables and output registers ([methodology.rpt](vivado/reports/methodology.rpt)).
3. `Synth 8-7129`: `if_addr[63:17]` and `if_addr[1:0]` are unused in `unified_mem.sv` (expected for 128 KiB word-aligned fetches).

## Repository Structure

```
.
├── rtl/
│   ├── include/cpu_defs.svh   # XLEN, alu_op_t, ctrl_t, pipeline structs
│   ├── core/
│   │   ├── top.sv
│   │   ├── pc_reg.sv
│   │   ├── control_unit.sv
│   │   ├── imm_gen.sv
│   │   ├── regfile.sv
│   │   ├── alu.sv
│   │   ├── branch_man.sv
│   │   ├── lsu.sv
│   │   ├── hazard_unit.sv
│   │   └── csr.sv
│   ├── mem/unified_mem.sv
│   └── periph/uart_sim.sv
├── tb/
├── programs/
├── vivado/
│   ├── synth.tcl
│   └── reports/
├── docs/
│   ├── sangam_cpu_rtl.pdf     # Vivado RTL schematic (vector)
│   └── sangam_cpu_rtl.svg
├── gpu/README.md
└── Makefile
```

## Memory Map

| Address Range | Size | Purpose |
|---|---|---|
| `0x00000 – 0x07FFF` | 32 KiB | `.text` (write-protected below `TEXT_END`) |
| `0x08000 – 0x0FFFF` | 32 KiB | `.data`, stack, GPU command/vertex buffers |
| `0x10000 – 0x1FFFF` | 64 KiB | Shared GPU framebuffer / textures |

## Commands

```bash
# Lint
make lint

# RV64I unit testbench (Verilator)
verilator --binary -Wno-TIMESCALEMOD -Wno-UNUSEDSIGNAL -Irtl/include \
  rtl/core/control_unit.sv rtl/core/imm_gen.sv rtl/core/alu.sv \
  rtl/core/branch_man.sv rtl/core/lsu.sv rtl/core/csr.sv tb/tb_rv64i.sv \
  --top-module tb_rv64i -Mdir sim/obj_rv64i -o sim_rv64i && ./sim/obj_rv64i/sim_rv64i

# Official rv64ui-p-* tests on main (requires sim/riscv-tests and riscv64-linux-gnu-gcc)
verilator --binary --timing -Wno-fatal -Irtl/include \
  rtl/core/pc_reg.sv rtl/core/control_unit.sv rtl/core/imm_gen.sv \
  rtl/core/regfile.sv rtl/core/alu.sv rtl/core/branch_man.sv \
  rtl/core/csr.sv rtl/core/lsu.sv rtl/core/hazard_unit.sv \
  rtl/core/top.sv rtl/mem/unified_mem.sv tb/tb_rv64ui.sv \
  --top-module tb_rv64ui -Mdir sim/obj_rv64ui -o sim_rv64ui
python3 scripts/run_rv64ui.py

# Vivado synthesis
make vivado-synth
```

## Next Steps (GPU)

With the 5-stage RV64I CPU and 128 KiB dual-port `unified_mem` in place (32/50 BRAM36 used, 18 free), next is building the GPU side to share that same memory:

1. Decide on the GPU architecture/interface and test it with a software simulator in `gpu/`.
2. Add a shared `valid`/`ready` bus arbiter in front of `unified_mem` Port A so CPU (later L1 I/D cache misses) and GPU share the 128 KiB RAM.
3. Implement a minimal GPU RTL core writing into the framebuffer region (`0x10000 – 0x1FFFF`) directly from CPU-written buffers (zero-copy).
4. Wire a VGA 2x/4x scanout controller to `unified_mem` Port B for live Basys 3 output.
