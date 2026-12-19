#!/usr/bin/env bash
# Stop hook: if any rtl/*.v or sim/tb_*.v changed since the last passing
# simulation, block the stop once and ask Claude to run the design-verifier
# subagent (.claude/agents/), which runs rtl-sim-run.sh and so marks a pass.
# While Claude continues because of this hook (stop_hook_active), the stop is
# allowed, so Claude can end its turn while the subagent runs in the background.
active=$(jq -r '.stop_hook_active // false')
cd "$CLAUDE_PROJECT_DIR" || exit 0

stamp=sim/results/xsim.dir/.rtl_sim_passed
if [ -f "$stamp" ]; then
    changed=$(find rtl sim -maxdepth 1 \( -path 'rtl/*.v' -o -path 'sim/tb_*.v' \) \
              -newer "$stamp" 2>/dev/null)
    [ -z "$changed" ] && exit 0
else
    changed="(no passing simulation recorded yet)"
fi

[ "$active" = "true" ] && exit 0

echo "RTL or testbench files changed since the last passing simulation:
$changed

Launch the design-verifier subagent to verify them.
When it reports back, relay the result to the user; if a testbench failed,
fix the cause (the next stop will ask for a new run)." >&2
exit 2
