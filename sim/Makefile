# Vivado xsim simulation flow.
#   make            compile, elaborate and run in batch; fail unless "TEST PASSED"
#   make wave       same, but open the xsim GUI with all signals
#   make clean      remove simulation outputs
#   make help       list targets and options
# Select a testbench with TOP, e.g. `make TOP=tb_foo` (source: sim/tb_foo.v).

TOP      ?= tb_uart_loopback
RTL_SRCS := $(wildcard ../rtl/*.v)
TB_SRCS  := $(TOP).v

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
	@echo "  clean    remove simulation outputs"
	@echo "  help     show this message"
	@echo ""
	@echo "Options:"
	@echo "  TOP=<name>  testbench top module, source sim/<name>.v (default: tb_uart_loopback)"
	@echo ""
	@echo "Testbenches: $(basename $(wildcard tb_*.v))"

compile:
	xvlog $(RTL_SRCS) $(TB_SRCS)

elab: compile
	xelab $(TOP) -s $(TOP) -debug typical

sim: elab
	xsim $(TOP) -R -log $(TOP).log
	@grep -q "TEST PASSED" $(TOP).log || { echo "*** $(TOP): SIMULATION FAILED ***"; exit 1; }

wave: elab
	xsim $(TOP) -gui -tclbatch wave.tcl

clean:
	rm -rf xsim.dir .Xil *.jou *.log *.pb *.wdb webtalk*
