#!/usr/bin/env bash
# PostToolUse hook: lint edited rtl/ Verilog files with Verilator.
# On lint failure, exits 2 so the messages are fed back to Claude.
f=$(jq -r '.tool_response.filePath // .tool_input.file_path')
case "$f" in
  "$CLAUDE_PROJECT_DIR"/rtl/*.v) ;;
  *) exit 0 ;;
esac
cd "$CLAUDE_PROJECT_DIR" || exit 0
# lint_stubs: port-only black boxes for Xilinx primitives (MMCME2_BASE, BUFG).
out=$(verilator --lint-only -Wall --timing -y rtl -y sim -y .claude/hooks/lint_stubs "$f" 2>&1) || {
  echo "$out" >&2
  exit 2
}
