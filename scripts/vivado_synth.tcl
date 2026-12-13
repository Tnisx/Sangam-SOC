# Non-project batch synthesis script for Sangam-SoC (Vivado)
set part [expr {[info exists ::env(VIVADO_PART)] ? $::env(VIVADO_PART) : "xc7a35tcpg236-1"}]

set rtl_srcs [list \
    "rtl/core/pc_reg.sv" \
    "rtl/core/control_unit.sv" \
    "rtl/core/imm_gen.sv" \
    "rtl/core/regfile.sv" \
    "rtl/core/alu.sv" \
    "rtl/core/branch_man.sv" \
    "rtl/core/csr.sv" \
    "rtl/core/top.sv" \
    "rtl/mem/instr_mem.sv" \
    "rtl/mem/data_mem.sv" \
    "rtl/mem/addr_decode.sv" \
    "rtl/periph/uart_sim.sv" \
]

read_verilog -sv $rtl_srcs
set_property include_dirs [list "rtl/include"] [current_fileset]

synth_design -top top -part $part

file mkdir sim
report_utilization -file sim/vivado_utilization.rpt
puts "Sangam-SoC Vivado RTL elaboration/compile completed for part $part."
