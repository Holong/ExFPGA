# Vivado non-project build flow.
#   make            synthesize, place and route with reports (same as make impl)
#   make bit        write build/bit/<TOP>.bit from the routed checkpoint
#   make program    program the board over JTAG
#   make clean      remove build outputs
#   make help       list targets and options
# Select the top module with TOP, e.g. `make TOP=foo_top`.
#
# `make bit` (and `make program`) never re-runs the implementation: it stops
# with an error if `make impl` has not been run for TOP, or if a source has
# changed since, so every bitstream comes from a result whose reports you saw.
#
# build/log      Vivado logs
# build/reports  timing / utilization / power / DRC reports
# build/bit      bitstreams
# build/session  checkpoints after synth, opt, place, route (open_checkpoint)

TOP    ?= uart_loopback_top
BUILD  := build
BIT    := $(BUILD)/bit/$(TOP).bit
SRCS   := $(wildcard ../rtl/*.v) ../constr/$(TOP).xdc
# Marks that session/post_route.dcp is a finished implementation of TOP.
ROUTED := $(BUILD)/session/$(TOP).routed
# Lowest CPU priority (Vivado runs several threads) so a build does not
# starve the terminal or the desktop. `make NICE=` runs at normal priority.
NICE   ?= nice -n 19
VIVADO := $(NICE) vivado -mode batch -nojournal -notrace
# Vivado renames an existing log to *_<pid>.backup.log; each recipe removes
# its old log first so backups do not pile up.

.PHONY: all impl bit program clean help

all: impl

help:
	@echo "Usage: make [target] [TOP=<top>]"
	@echo ""
	@echo "Targets:"
	@echo "  all      (default) same as impl"
	@echo "  impl     synthesize, place and route; write reports and checkpoints"
	@echo "  bit      write build/bit/<TOP>.bit from the routed checkpoint"
	@echo "           (refuses if timing fails; never re-runs impl: errors if"
	@echo "           impl was not run for TOP or a source changed since)"
	@echo "  program  program the board over JTAG with build/bit/<TOP>.bit"
	@echo "           (runs bit first if needed, under the same rules)"
	@echo "  clean    remove build outputs"
	@echo "  help     show this message"
	@echo ""
	@echo "Options:"
	@echo "  TOP=<name>  top module to build, pins from constr/<name>.xdc (default: uart_loopback_top)"
	@echo ""
	@echo "Outputs (build/): log/ reports/ bit/ session/ (post_synth/opt/place/route .dcp)"
	@echo "Top candidates (rtl/*_top.v): $(basename $(notdir $(wildcard ../rtl/*_top.v)))"

impl: $(ROUTED)

# The checkpoints are shared by all tops, so drop every top's mark first.
$(ROUTED): $(SRCS) build.tcl
	@mkdir -p $(BUILD)/log $(BUILD)/session
	@rm -f $(BUILD)/session/*.routed $(BUILD)/log/build.log
	$(VIVADO) -log $(BUILD)/log/build.log -source build.tcl -tclargs $(TOP) $(BUILD)
	@touch $@

bit:
	@test -f $(ROUTED) || { echo "*** No implementation of $(TOP): run 'make impl TOP=$(TOP)' first ***"; exit 1; }
	@for f in $(SRCS) build.tcl; do \
	    if [ $$f -nt $(ROUTED) ]; then \
	        echo "*** $$f changed since the last impl: run 'make impl TOP=$(TOP)' first ***"; exit 1; \
	    fi; \
	done
	@if [ $(BIT) -nt $(ROUTED) ] && [ $(BIT) -nt bitstream.tcl ]; then \
	    echo "$(BIT) is up to date"; \
	else \
	    mkdir -p $(BUILD)/log && rm -f $(BUILD)/log/bitstream.log && \
	    $(VIVADO) -log $(BUILD)/log/bitstream.log -source bitstream.tcl -tclargs $(TOP) $(BUILD); \
	fi

program: bit
	@mkdir -p $(BUILD)/log && rm -f $(BUILD)/log/program.log
	$(VIVADO) -log $(BUILD)/log/program.log -source program.tcl -tclargs $(BIT)

clean:
	rm -rf $(BUILD) .Xil *.jou *.log usage_statistics_webtalk.*
