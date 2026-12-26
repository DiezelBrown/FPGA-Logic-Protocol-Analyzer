# Run with vivado -mode batch -source hardware/build.tcl
set root [file dirname [file dirname [file normalize [info script]]]]
set out [file join $root build]
if {![file isdirectory $out]} {file mkdir $out}
cd $out
create_project -in_memory -part xc7a35tcpg236-1
read_verilog [lsort [glob [file join $root rtl *.v]]]
read_verilog [file join $root hardware basys3_top.v]
read_xdc [file join $root hardware basys3_constraints.xdc]
synth_design -top basys3_top -part xc7a35tcpg236-1
report_utilization -file synthesis.rpt
opt_design
place_design
route_design
report_utilization -file utilization.rpt
report_route_status -file routing.rpt
report_timing_summary -delay_type min_max -report_unconstrained -max_paths 10 -file timing.rpt
check_timing -verbose -file constraints.rpt
report_drc -file drc.rpt
write_bitstream -force basys3_top.bit
