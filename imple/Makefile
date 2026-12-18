# Vivado non-project build flow.
#   make            synthesize, implement and write build/bit/<TOP>.bit
#   make program    program the board over JTAG (rebuilds first if sources changed)
#   make clean      remove build outputs
# Select the top module with TOP, e.g. `make TOP=foo_top`.
#
# build/log      Vivado logs
# build/reports  timing / utilization / power / DRC reports
# build/bit      bitstreams
# build/session  checkpoints after synth, opt, place, route (open_checkpoint)

TOP    ?= seg7_timer_top
BUILD  := build
BIT    := $(BUILD)/bit/$(TOP).bit
SRCS   := $(wildcard ../rtl/*.v) ../constr/constraints.xdc
VIVADO := vivado -mode batch -nojournal -notrace

.PHONY: all bit program clean

all: bit

bit: $(BIT)

$(BIT): $(SRCS) build.tcl
	@mkdir -p $(BUILD)/log
	$(VIVADO) -log $(BUILD)/log/build.log -source build.tcl -tclargs $(TOP) $(BUILD)

program: $(BIT)
	@mkdir -p $(BUILD)/log
	$(VIVADO) -log $(BUILD)/log/program.log -source program.tcl -tclargs $(BIT)

clean:
	rm -rf $(BUILD) .Xil *.jou *.log usage_statistics_webtalk.*
