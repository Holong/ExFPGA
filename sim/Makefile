# Vivado xsim simulation flow.
#   make            compile, elaborate and run in batch; fail unless "TEST PASSED"
#   make wave       same, but open the xsim GUI with all signals
#   make clean      remove simulation outputs
# Select a testbench with TOP, e.g. `make TOP=tb_foo` (source: sim/tb_foo.v).

TOP      ?= tb_counter
RTL_SRCS := $(wildcard ../rtl/*.v)
TB_SRCS  := $(TOP).v

.PHONY: all compile elab sim wave clean

all: sim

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
