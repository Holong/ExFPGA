#!/usr/bin/env bash
# Run every sim/tb_*.v testbench. On success, mark the current RTL and
# testbenches as passing for the Stop hook (rtl-sim.sh).
# Run from anywhere; meant for the subagent the Stop hook asks for.
cd "$(dirname "$0")/../.." || exit 1

stamp=sim/results/xsim.dir/.rtl_sim_passed
fail=0
mkdir -p sim/results
for tb in sim/tb_*.v; do
    top=$(basename "$tb" .v)
    # Full make output (compile/elaborate warnings included) per testbench.
    mlog=sim/results/$top.make.log
    if make -C sim TOP="$top" > "$mlog" 2>&1; then
        echo "PASS  $top  (log: sim/results/$top.log, make: $mlog)"
    else
        fail=1
        echo "FAIL  $top  (log: sim/results/$top.log, make: $mlog)"
        tail -n 20 "$mlog" | sed 's/^/    /'
    fi
done

if [ "$fail" -eq 0 ]; then
    touch "$stamp"
    echo "All testbenches passed; marked as passing."
else
    exit 1
fi
