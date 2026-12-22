RTL_INC := rtl/include
RTL_SRCS := \
	rtl/core/pc_reg.sv \
	rtl/core/control_unit.sv \
	rtl/core/imm_gen.sv \
	rtl/core/regfile.sv \
	rtl/core/alu.sv \
	rtl/core/branch_man.sv \
	rtl/core/csr.sv \
	rtl/core/lsu.sv \
	rtl/core/hazard_unit.sv \
	rtl/core/top.sv \
	rtl/mem/unified_mem.sv

VIVADO_BIN ?= /home/tnisx/Vivado/2026.1/Vivado/bin
XVLOG      := $(if $(shell command -v xvlog 2>/dev/null),xvlog,$(VIVADO_BIN)/xvlog)
XELAB      := $(if $(shell command -v xelab 2>/dev/null),xelab,$(VIVADO_BIN)/xelab)
XSIM       := $(if $(shell command -v xsim 2>/dev/null),xsim,$(VIVADO_BIN)/xsim)
VIVADO     := $(if $(shell command -v vivado 2>/dev/null),vivado,$(VIVADO_BIN)/vivado)

.PHONY: lint clean sim-print sim-sum sim-fib sim-sort \
        xsim-print xsim-sum xsim-fib xsim-sort xsim-alu xsim-regfile vivado-synth

lint:
	verilator --lint-only -Wall -I$(RTL_INC) $(RTL_SRCS) --top-module top

sim-print:
	mkdir -p sim
	iverilog -g2012 -I$(RTL_INC) -o sim/print.vvp $(RTL_SRCS) tb/tb_print.sv
	vvp sim/print.vvp

sim-sum:
	mkdir -p sim
	iverilog -g2012 -I$(RTL_INC) -o sim/sum.vvp $(RTL_SRCS) tb/tb_sum.sv
	vvp sim/sum.vvp

sim-fib:
	mkdir -p sim
	iverilog -g2012 -I$(RTL_INC) -o sim/fib.vvp $(RTL_SRCS) tb/tb_fibonacci.sv
	vvp sim/fib.vvp

sim-sort:
	mkdir -p sim
	iverilog -g2012 -I$(RTL_INC) -o sim/sort.vvp $(RTL_SRCS) tb/tb_bubble_sort.sv
	vvp sim/sort.vvp

define run_xsim
	mkdir -p sim
	$(XVLOG) -sv -i $(RTL_INC) $(RTL_SRCS) $(1) -log sim/xvlog_$(2).log
	$(XELAB) -debug typical $(2) -s $(2)_sim -log sim/xelab_$(2).log
	$(XSIM) $(2)_sim -runall -log sim/xsim_$(2).log
endef

xsim-print:
	$(call run_xsim,tb/tb_print.sv,tb_print)

xsim-sum:
	$(call run_xsim,tb/tb_sum.sv,tb_sum)

xsim-fib:
	$(call run_xsim,tb/tb_fibonacci.sv,tb_fibonacci)

xsim-sort:
	$(call run_xsim,tb/tb_bubble_sort.sv,tb_bubble_sort)

xsim-alu:
	$(call run_xsim,tb/tb_alu.sv,tb_alu)

xsim-regfile:
	$(call run_xsim,tb/tb_regfile.sv,tb_regfile)

vivado-synth:
	mkdir -p vivado/logs vivado/reports
	$(VIVADO) -mode batch -source vivado/synth.tcl -journal vivado/logs/vivado.jou -log vivado/logs/vivado.log

clean:
	rm -rf sim/*.vvp sim/*.vcd sim/*.log sim/*.jou sim/*.rpt vivado/logs/*.log vivado/logs/*.jou obj_dir xsim.dir *.jou *.log *.pb *.wdb .Xil
