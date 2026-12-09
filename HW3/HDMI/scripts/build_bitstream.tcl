# Run from the repository root: vivado -mode batch -source HW3/HDMI/scripts/build_bitstream.tcl
set script_dir [file dirname [file normalize [info script]]]
source [file join $script_dir create_project.tcl]
launch_runs synth_1 -jobs 4
wait_on_run synth_1
set synth_status [get_property STATUS [get_runs synth_1]]
puts "Synthesis status: $synth_status"
if {[string first "Complete" $synth_status] < 0} {
    error "Synthesis failed. Check Vivado run logs."
}
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
set impl_status [get_property STATUS [get_runs impl_1]]
puts "Implementation status: $impl_status"
if {[string first "Complete" $impl_status] < 0} {
    error "Implementation/bitstream generation failed. Check Vivado run logs."
}
puts "Bitstream generation finished. Check vivado_project/HW3_HDMI_EGO_XZ7_RGB_BARS_V9.runs/impl_1/"
