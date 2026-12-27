# Sangam-SoC

RV64I (`XLEN=64`) RISC-V SoC targeting a 5-stage pipelined processor, L1 caches, and shared CPU/GPU unified memory on Digilent Basys 3 (`xc7a35tcpg236-1`).

## Status (`main`)

Implemented:
- 5-stage pipeline (`IF -> ID -> EX -> MEM -> WB`) in [top.sv](rtl/core/top.sv) with pipeline register structs (`if_id`, `id_ex`, `ex_mem`, `mem_wb`) in [cpu_defs.svh](rtl/include/cpu_defs.svh).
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
- Verilator lint (`make lint`): 0 errors (3 pre-existing warnings: `SIMILARNAME` in `pc_reg.sv`, unused `auipc_val` in `top.sv`, unused `if_addr` bits in `unified_mem.sv`).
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
| Slice LUTs | 144,847 (696.38%) | 3,694 (17.76%) | 3,214 (15.45%) |
| LUT as Logic | 144,847 | 3,694 | 3,126 |
| LUT as Distributed RAM | 0 | 0 | 88 (`RAM32M`) |
| Slice FFs | 33,442 (80.39%) | 2,388 (5.74%) | 892 (2.14%) |
| F7 / F8 Muxes | 17,483 / 8,741 | 605 / 6 | 11 / 0 |
| Latches | 0 | 0 | 0 |
| Block RAM (`RAMB36E1`) | 0 / 50 | 32 / 50 (64%) | 32 / 50 (64%) |
| DSPs | 0 / 90 | 0 / 90 | 0 / 90 |
| Bonded IOBs | 66 / 106 | 130 / 106 | 130 / 106 |
| WNS @ 100 MHz | -6.109 ns | -8.093 ns | -3.813 ns |
| TNS (failing / total) | -219,381.6 ns (66,048 / 66,908) | -10,199.3 ns (2,609 / 5,806) | -473.9 ns (974 / 4,025) |
| WHS / WPWS | +0.236 ns / +4.500 ns | +0.176 ns / +4.500 ns | +0.059 ns / +3.750 ns |
| Post-synth Fmax | ~62.1 MHz | ~55.3 MHz | ~72.4 MHz |
| Synth time | 10m 49s | ~1m 15s | ~41 s |
| Power @ 100 MHz (est.) | 0.285 W (no BRAM) | 0.440 W | 0.410 W |

Notes:
- The RV32I single-cycle repo uses combinational `data_mem`, so Vivado cannot infer BRAM and maps the array to flip-flops and mux trees (144,847 LUTs, 33,442 FFs).
- Moving to synchronous BRAM in `unified_mem.sv` fits 128 KiB into 32/50 `RAMB36E1` tiles, leaving 18 tiles for caches and GPU FIFOs.
- Removing `rst` from `regfile.sv` let Vivado infer 22 `RAM32M` distributed RAMs (88 LUTs, 0 FFs) instead of 2,048 FFs + 32:1 mux trees. That is why total FFs dropped from 2,388 to 892 even with the 4 pipeline registers (491 FFs).
- Moving the branch comparator out of `alu.sv` into `branch_man.sv` (EX stage, comparing `fw_rs1`/`fw_rs2` directly) raised post-synth Fmax from **64.8 MHz → 72.4 MHz (+11.7%)** and cut TNS by **81%** (`-2,493.1 ns → -473.9 ns`), at the cost of `+375` LUTs (`2,839 → 3,214`) for the dedicated 64-bit comparator (while dropping F7 muxes from `127 → 11`).

### Hierarchical Utilization (`main`, [utilization_hier.rpt](vivado/reports/utilization_hier.rpt))

| Instance | Module | Total LUTs | Logic LUTs | LUTRAMs | FFs | `RAMB36E1` |
|---|---|---:|---:|---:|---:|---:|
| `top` | `(top)` | 3,214 | 3,126 | 88 | 892 | 32 |
| `(top)` | pipeline regs | 1 | 1 | 0 | 491 | 0 |
| `topcsr` | `csr` | 748 | 748 | 0 | 322 | 0 |
| `toppc` | `pc_reg` | 364 | 364 | 0 | 78 | 0 |
| `topreg` | `regfile` | 89 | 1 | 88 | 0 | 0 |
| `topum` | `unified_mem` | 1,976 | 1,976 | 0 | 1 | 32 |

### Critical Path (`main`, [timing_paths.rpt](vivado/reports/timing_paths.rpt))

#### Why the old worst path was 34 levels (`15.327 ns`, ~64.8 MHz)
Before moving the comparator out of `alu.sv`, branches waited behind the entire ALU and fed straight into the PC target adder:
- **Path:** `ex_mem_reg[rd][3]/C` → `toppc/pc_reg[61]/D` (`34` levels, `CARRY4=20`, `6.348 ns` logic + `8.979 ns` routing)
  1. **EX forwarding select/mux** (`4` LUTs: `LUT5 → LUT6 → LUT5 → LUT3`) — compares `ex_mem.rd == id_ex.rs` and picks forwarded operands.
  2. **ALU result `[29]`** (`6` levels: `LUT5 → LUT6 → LUT3 → LUT6 → MUXF7 → LUT6`).
  3. **64-bit `zero` flag detection** (`6` levels: `LUT3` → `4× CARRY4` → `LUT4`) — checks `result == 64'd0` through a carry-chain reduction.
  4. **Branch decision → `pc_next` mux** (`2` LUTs: `LUT6 → LUT6`).
  5. **64-bit `pc_next` adder** (`16× CARRY4` up to bit 61, `topcsr/pc_reg[3..63]_i_1`) — Vivado folded the target select into a shared 64-bit adder chain driven by the branch decision.

#### New worst path: 24 levels (`13.101 ns`, ~72.4 MHz)
With `branch_man.sv` comparing `fw_rs1`/`fw_rs2` in parallel with the ALU (and `zero` removed from `alu.sv`), the branch-to-PC path is no longer the bottleneck:
- **Path:** `id_ex_reg[rs2][2]/C` → `topum/ram_reg_0_0/WEA[0]` (`24` levels, `CARRY4=12`, `4.717 ns` logic + `8.384 ns` routing)
  1. **EX forwarding select** (`2` LUTs: `LUT4 → LUT6`, fanout `127`).
  2. **Operand prep / forwarding mux** (`4` LUTs: `LUT4 → LUT5 → LUT2 → LUT1`).
  3. **64-bit ALU address adder** (`11× CARRY4` + `3` LUTs: `LUT6 → LUT6 → LUT3`) — computes `d_addr[57]`.
  4. **`unified_mem` bounds check** (`1` `LUT2` + `1` `CARRY4`) — computes `d_inram` (`d_addr < MEM_BYTES`).
  5. **BRAM write-enable gating** (`2` LUTs: `LUT4 → LUT6`) → `RAMB36E1/WEA[0]` (`0.532 ns` setup).

### Speed Test: `sum 1..20` (63 dynamic instructions)

| Core | Cycles | CPI | Tmin (1/Fmax) | Wall time |
|---|---:|---:|---:|---:|
| RV32I Single-Cycle (does not fit Basys 3) | 63 | 1.00 | 16.109 ns | 1,014.9 ns |
| RV64I Single-Cycle (Dec 15) | 63 | 1.00 | 18.093 ns | 1,139.9 ns |
| RV64I 5-Stage Pipelined (`main`) | 105 | 1.67 | 13.813 ns | 1,450.4 ns |

`sum 1..20` is a 3-instruction loop with a taken branch every 3rd instruction, which is the worst case for a 2-cycle EX branch penalty (5 cycles per 3 instructions). On code with fewer back-to-back taken branches, the pipelined core runs closer to CPI 1.0 at 72.4 MHz.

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
