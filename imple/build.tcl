# Vivado non-project build: synthesis -> implementation -> bitstream.
# Usage: vivado -mode batch -source build.tcl -tclargs <top> <build_dir>
#
# Outputs under <build_dir>:
#   session/  checkpoints (.dcp) after each major step; reopen with open_checkpoint
#   reports/  timing, utilization, power and DRC reports
#   bit/      <top>.bit
# Logs (build/log/) are written by the Makefile via `vivado -log`.

set top       [lindex $argv 0]
set build_dir [lindex $argv 1]
set part      xc7a100tcsg324-1
set root      [file normalize [file join [file dirname [info script]] ..]]

set ses_dir $build_dir/session
set rpt_dir $build_dir/reports
set bit_dir $build_dir/bit
file mkdir $ses_dir $rpt_dir $bit_dir

read_verilog [glob [file join $root rtl *.v]]
read_xdc     [file join $root constr $top.xdc]

# Synthesis
synth_design -top $top -part $part
write_checkpoint -force $ses_dir/post_synth.dcp
report_utilization    -file $rpt_dir/post_synth_util.rpt
report_timing_summary -file $rpt_dir/post_synth_timing.rpt

# Implementation
opt_design
write_checkpoint -force $ses_dir/post_opt.dcp

place_design
write_checkpoint -force $ses_dir/post_place.dcp
# place_design writes its clock placement report into the working directory.
if {[file exists clockInfo.txt]} {
    file rename -force clockInfo.txt $rpt_dir/post_place_clock_info.txt
}

route_design
write_checkpoint -force $ses_dir/post_route.dcp
report_timing_summary -file $rpt_dir/post_route_timing.rpt
check_timing          -file $rpt_dir/post_route_check_timing.rpt
report_utilization    -file $rpt_dir/post_route_util.rpt
report_power          -file $rpt_dir/post_route_power.rpt
report_drc            -file $rpt_dir/post_route_drc.rpt

# Stop before the bitstream if setup or hold timing is not met.
set wns [get_property SLACK [get_timing_paths -delay_type max]]
set whs [get_property SLACK [get_timing_paths -delay_type min]]
puts "Timing: WNS = $wns ns, WHS = $whs ns"
if {$wns < 0 || $whs < 0} {
    error "Timing not met (WNS = $wns ns, WHS = $whs ns)"
}

# Bitstream
write_bitstream -force $bit_dir/$top.bit
