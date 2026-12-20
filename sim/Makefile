# Vivado xsim simulation flow.
#   make            compile, elaborate and run in batch; fail unless "TEST PASSED"
#   make wave       same, but open the xsim GUI with all signals
#   make clean      remove simulation outputs (results/)
#   make help       list targets and options
# Select a testbench with TOP, e.g. `make TOP=tb_foo` (source: sim/tb_foo.v).
# All tool outputs (logs, waveforms, xsim.dir) go to sim/results/.

TOP      ?= tb_uart_loopback
RES      := results
RTL_SRCS := $(abspath $(wildcard ../rtl/*.v))
TB_SRCS  := $(abspath $(TOP).v)
# Xilinx primitives (MMCME2_BASE, BUFG, ...) come from the precompiled
# unisims_ver library; glbl drives their global set/reset.
GLBL     := $(abspath $(dir $(shell which xvlog))/../data/verilog/src/glbl.v)
# Run the tools at the lowest CPU priority so long simulations do not starve
# the terminal or the desktop. Override with `make NICE=` to run at normal priority.
NICE     ?= nice -n 19

.PHONY: all compile elab sim wave clean help

all: sim

help:
	@echo "Usage: make [target] [TOP=<testbench>]"
	@echo ""
	@echo "Targets:"
	@echo "  all      (default) same as sim"
	@echo "  compile  compile rtl/*.v and the testbench with xvlog"
	@echo "  elab     compile, then elaborate with xelab"
	@echo "  sim      compile, elaborate and run in batch; fails unless the log has \"TEST PASSED\""
	@echo "  wave     compile, elaborate and open the xsim GUI (signals from wave.tcl)"
	@echo "  clean    remove simulation outputs (results/)"
	@echo "  help     show this message"
	@echo ""
	@echo "Options:"
	@echo "  TOP=<name>  testbench top module, source sim/<name>.v (default: tb_uart_loopback)"
	@echo ""
	@echo "Testbenches: $(basename $(wildcard tb_*.v))"

compile:
	mkdir -p $(RES)
	cd $(RES) && $(NICE) xvlog $(RTL_SRCS) $(TB_SRCS) $(GLBL)

elab: compile
	cd $(RES) && $(NICE) xelab $(TOP) glbl -L unisims_ver -s $(TOP) -debug typical

# xsim renames an existing log/journal to *_<pid>.backup.*; remove the old
# ones first so backups do not pile up.
sim: elab
	cd $(RES) && rm -f $(TOP).log xsim.jou && $(NICE) xsim $(TOP) -R -log $(TOP).log
	@grep -q "TEST PASSED" $(RES)/$(TOP).log || { echo "*** $(TOP): SIMULATION FAILED ***"; exit 1; }

wave: elab
	cd $(RES) && rm -f xsim.log xsim.jou && xsim $(TOP) -gui -tclbatch $(abspath wave.tcl)

clean:
	rm -rf $(RES) xsim.dir .Xil *.jou *.log *.pb *.wdb webtalk*
