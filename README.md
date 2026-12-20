# ExFPGA
Example project of practicing FPGA

## Vivado MCP server

`.mcp.json` registers `vivado_mcp` as the
`vivado` MCP server for Claude Code. It has no machine-specific paths, so each
machine needs one of:

- `vivado_mcp` on PATH, e.g.
  `ln -s /path/to/MCP_Vivado/vivado_mcp ~/.local/bin/vivado_mcp`
- or `export VIVADO_MCP=/path/to/MCP_Vivado/vivado_mcp`

Vivado is taken from `$VIVADO_BIN` if set, otherwise `vivado` on PATH.
Tool calls are logged to `imple/build/log/vivado_mcp.log`.
Restart Claude Code after changing the setup.
