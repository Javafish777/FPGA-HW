set root [file normalize [file join [file dirname [info script]] ..]]
set output [file join $root build]
file mkdir $output
cd $output

set_param general.maxThreads 2
set part xc7z020clg484-1
read_verilog -sv [file join $root rtl pong_pkg.sv]
foreach file [glob -directory [file join $root rtl] *.sv] {
    if {[file tail $file] ne "pong_pkg.sv"} {
        read_verilog -sv $file
    }
}
read_xdc [file join $root constraints ego_xz7.xdc]
synth_design -top ego_xz7_pong -part $part
opt_design
place_design
route_design
report_timing_summary -report_unconstrained -file timing.rpt
report_utilization -file utilization.rpt
report_drc -file drc.rpt
report_io -file io.rpt

foreach delay {max min} {
    set worst [get_timing_paths -delay_type $delay -max_paths 1]
    if {[llength $worst] == 0 || [get_property SLACK $worst] < 0} {
        error "Timing check failed ($delay). See $output/timing.rpt"
    }
}
write_bitstream -force [file join $output HW6.bit]
