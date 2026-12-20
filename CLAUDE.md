# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Target

- Board: Digilent Nexys4-DDR, part `xc7a100tcsg324-1`
- Toolchain: Vivado 2026.1 (`~/Tools/Xilinx/2026.1/Vivado/bin`, on PATH)
- Goal: write Verilog, build a bitstream, and verify behavior on the real board.

## Layout

- `rtl/` — synthesizable RTL (`.v`)
- `sim/` — testbenches and simulation scripts
- `imple/` — synthesis / implementation / bitstream / programming environment
- `constr/<top>.xdc` — pin constraints for each top module, read by the build for `TOP=<top>`. Port names must match the top module exactly.
- `constr/constraints.xdc` — Digilent master XDC, reference only (not read by the build); copy the needed pin lines from it into `constr/<top>.xdc`.

## Flow

- Simulation: Vivado **xsim** via `make -C sim TOP=tb_<name>` (compiles all `rtl/*.v` + `sim/tb_<name>.v`). Testbenches must print `TEST PASSED` — the Makefile fails otherwise. `make -C sim wave TOP=...` opens the GUI. All sim outputs (logs, `.wdb`, `xsim.dir`) go to `sim/results/`; `make -C sim clean` removes them.
- Build: Vivado **Tcl non-project mode**, in two steps so reports can be reviewed before a bitstream exists:
  - `make -C imple impl TOP=<top>` (the default target) runs `build.tcl`: synth → opt → place → route, writing reports and checkpoints. It does not stop on failed timing; it only reports it.
  - `make -C imple bit TOP=<top>` runs `bitstream.tcl`: opens `session/post_route.dcp` and writes `bit/<top>.bit`, refusing if timing fails. It never re-runs impl: it errors if impl was not run for that top or a source changed since (tracked by `session/<top>.routed`).
  - `make -C imple program TOP=<top>` programs the board over JTAG (runs `bit` first, same rules).
  - Outputs go to `imple/build/{log,reports,bit,session}/`, shared by all tops and overwritten per build. No GUI `.xpr` projects.
- All `rtl/*.v` files go into every build; the only XDC read is `constr/<top>.xdc`, which must exist for the top being built.
- Run Vivado/xsim with the working directory inside `imple/` or `sim/` so `.jou`/`.log`/`xsim.dir` don't land in the repo root.

## RTL conventions

- Verilog-2001 only — no SystemVerilog syntax, files are `.v`.
- Port names use `i_` (input) / `o_` (output) prefixes, matching the XDC (`i_xtal` 100 MHz clock, `i_rst` = BTNC, active-high).
- Instance names use a `u_` prefix (e.g. `u_vga_ctrl`).

## Communication

- Reply to the user in Korean.
- This does not change the language of files: RTL/testbench comments and commit messages stay in English, `docs/` specs stay in Korean.
