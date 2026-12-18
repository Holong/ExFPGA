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
- `constr/constraints.xdc` — pin constraints (Digilent master XDC). Enable a pin by uncommenting its line; port names in the XDC must match the top module exactly.

## Flow

- Build: Vivado **Tcl non-project mode** in batch (`vivado -mode batch -source <script>.tcl`), scripts live in `imple/`. No GUI `.xpr` projects.
- Simulation: Vivado **xsim** (`xvlog` → `xelab` → `xsim`), run from `sim/`.
- Run Vivado/xsim with the working directory inside `imple/` or `sim/` so `.jou`/`.log`/`xsim.dir` don't land in the repo root.

## RTL conventions

- Verilog-2001 only — no SystemVerilog syntax, files are `.v`.
- Port names use `i_` (input) / `o_` (output) prefixes, matching the XDC (`i_xtal` 100 MHz clock, `i_rst` = BTNC, active-high).
- Instance names use a `u_` prefix (e.g. `u_vga_ctrl`).
