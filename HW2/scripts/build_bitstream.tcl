# Run from the repository root: vivado -mode batch -source HW2/scripts/build_bitstream.tcl
set script_dir [file dirname [file normalize [info script]]]
source [file join $script_dir create_project.tcl]

launch_runs synth_1 -jobs 4
wait_on_run synth_1
if {[get_property PROGRESS [get_runs synth_1]] ne "100%"} {
    error "HW2 synthesis failed."
}

launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
set bitstream [file join [get_property DIRECTORY [get_runs impl_1]] HW2.bit]
if {[get_property PROGRESS [get_runs impl_1]] ne "100%" || ![file isfile $bitstream]} {
    error "HW2 bitstream generation failed."
}
puts "HW2 bitstream: $bitstream"
