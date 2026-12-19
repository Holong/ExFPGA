# Write the bitstream from the routed checkpoint made by build.tcl.
# Usage: vivado -mode batch -source bitstream.tcl -tclargs <top> <build_dir>
#
# Reads  <build_dir>/session/post_route.dcp
# Writes <build_dir>/bit/<top>.bit
# Refuses if setup or hold timing is not met.

set top       [lindex $argv 0]
set build_dir [lindex $argv 1]

set bit_dir $build_dir/bit
file mkdir $bit_dir

open_checkpoint $build_dir/session/post_route.dcp

set wns [get_property SLACK [get_timing_paths -delay_type max]]
set whs [get_property SLACK [get_timing_paths -delay_type min]]
puts "Timing: WNS = $wns ns, WHS = $whs ns"
if {$wns < 0 || $whs < 0} {
    error "Timing not met (WNS = $wns ns, WHS = $whs ns); no bitstream written"
}

write_bitstream -force $bit_dir/$top.bit
