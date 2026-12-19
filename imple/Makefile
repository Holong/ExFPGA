# Vivado non-project build flow.
#   make            synthesize, implement and write build/bit/<TOP>.bit
#   make program    program the board over JTAG (rebuilds first if sources changed)
#   make clean      remove build outputs
#   make help       list targets and options
# Select the top module with TOP, e.g. `make TOP=foo_top`.
#
# build/log      Vivado logs
# build/reports  timing / utilization / power / DRC reports
# build/bit      bitstreams
# build/session  checkpoints after synth, opt, place, route (open_checkpoint)

TOP    ?= uart_loopback_top
BUILD  := build
BIT    := $(BUILD)/bit/$(TOP).bit
SRCS   := $(wildcard ../rtl/*.v) ../constr/$(TOP).xdc
VIVADO := vivado -mode batch -nojournal -notrace

.PHONY: all bit program clean help

all: bit

help:
	@echo "Usage: make [target] [TOP=<top>]"
	@echo ""
	@echo "Targets:"
	@echo "  all      (default) same as bit"
	@echo "  bit      synthesize, implement and write build/bit/<TOP>.bit"
	@echo "           (stops before the bitstream if timing fails)"
	@echo "  program  program the board over JTAG; rebuilds first if sources changed"
	@echo "  clean    remove build outputs"
	@echo "  help     show this message"
	@echo ""
	@echo "Options:"
	@echo "  TOP=<name>  top module to build, pins from constr/<name>.xdc (default: uart_loopback_top)"
	@echo ""
	@echo "Outputs (build/): log/ reports/ bit/ session/ (post_synth/opt/place/route .dcp)"
	@echo "Top candidates (rtl/*_top.v): $(basename $(notdir $(wildcard ../rtl/*_top.v)))"

bit: $(BIT)

$(BIT): $(SRCS) build.tcl
	@mkdir -p $(BUILD)/log
	$(VIVADO) -log $(BUILD)/log/build.log -source build.tcl -tclargs $(TOP) $(BUILD)

program: $(BIT)
	@mkdir -p $(BUILD)/log
	$(VIVADO) -log $(BUILD)/log/program.log -source program.tcl -tclargs $(BIT)

clean:
	rm -rf $(BUILD) .Xil *.jou *.log usage_statistics_webtalk.*
