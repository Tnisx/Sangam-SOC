# Non-project batch synthesis & reporting script for Sangam-SoC (Vivado)
set part          [expr {[info exists ::env(VIVADO_PART)]       ? $::env(VIVADO_PART)       : "xc7a35tcpg236-1"}]
set clk_period_ns [expr {[info exists ::env(VIVADO_CLK_PERIOD)] ? $::env(VIVADO_CLK_PERIOD) : "10.000"}]

set rtl_srcs [list \
    "rtl/core/pc_reg.sv" \
    "rtl/core/control_unit.sv" \
    "rtl/core/imm_gen.sv" \
    "rtl/core/regfile.sv" \
    "rtl/core/alu.sv" \
    "rtl/core/branch_man.sv" \
    "rtl/core/csr.sv" \
    "rtl/core/lsu.sv" \
    "rtl/core/hazard_unit.sv" \
    "rtl/core/top.sv" \
    "rtl/mem/unified_mem.sv" \
]

read_verilog -sv $rtl_srcs
set_property include_dirs [list "rtl/include"] [current_fileset]

synth_design -top top -part $part

file mkdir vivado/reports

create_clock -name sys_clk -period $clk_period_ns [get_ports clk]

catch { report_utilization -file vivado/reports/utilization.rpt } err { puts "REPORT_ERR utilization: $err" }
catch { report_utilization -hierarchical -hierarchical_depth 4 -file vivado/reports/utilization_hier.rpt } err { puts "REPORT_ERR utilization_hier: $err" }
catch { report_ram_utilization -file vivado/reports/ram_utilization.rpt } err { puts "REPORT_ERR ram_utilization: $err" }
catch { report_timing_summary -delay_type min_max -report_unconstrained -max_paths 10 -input_pins -routable_nets -file vivado/reports/timing_summary.rpt } err { puts "REPORT_ERR timing_summary: $err" }
catch { report_timing -max_paths 5 -sort_by slack -path_type full_clock_expanded -file vivado/reports/timing_paths.rpt } err { puts "REPORT_ERR timing_paths: $err" }
catch { report_clocks -file vivado/reports/clocks.rpt } err { puts "REPORT_ERR clocks: $err" }
catch { report_clock_networks -file vivado/reports/clock_networks.rpt } err { puts "REPORT_ERR clock_networks: $err" }
catch { check_timing -verbose -file vivado/reports/check_timing.rpt } err { puts "REPORT_ERR check_timing: $err" }
catch { report_high_fanout_nets -max_nets 15 -file vivado/reports/high_fanout.rpt } err { puts "REPORT_ERR high_fanout: $err" }
catch { report_design_analysis -logic_level_distribution -complexity -file vivado/reports/design_analysis.rpt } err { puts "REPORT_ERR design_analysis: $err" }
catch { report_drc -file vivado/reports/drc.rpt } err { puts "REPORT_ERR drc: $err" }
catch { report_methodology -file vivado/reports/methodology.rpt } err { puts "REPORT_ERR methodology: $err" }
catch { report_power -file vivado/reports/power.rpt } err { puts "REPORT_ERR power: $err" }

puts "Sangam-SoC Vivado synthesis and reporting completed for part $part."
