# Run in Vivado Tcl Console from the repository root:
# source HW5/scripts/create_project.tcl
set hw5_dir [file dirname [file dirname [file normalize [info script]]]]
set project_dir [file join $hw5_dir vivado_project]

create_project HW5 $project_dir -part xc7z020clg484-1 -force
set_property target_language VHDL [current_project]

set sources [list \
    [file join $hw5_dir src button_debounce.vhd] \
    [file join $hw5_dir src HW4_V3.vhd] \
    [file join $hw5_dir src ADV7511_INIT.vhd] \
    [file join $hw5_dir src HW4_HDMI_VIDEO.vhd] \
    [file join $hw5_dir src HW4_HDMI_TOP.vhd]]
set testbench [file join $hw5_dir sim HW4_HDMI_TOP_tb.vhd]
add_files $sources
add_files -fileset sim_1 $testbench
add_files -fileset constrs_1 [file join $hw5_dir constraints HW4_HDMI_EGO_XZ7.xdc]
set_property file_type {VHDL 2008} [get_files [concat $sources [list $testbench]]]
set_property top HW4_HDMI_TOP [get_filesets sources_1]
set_property top HW4_HDMI_TOP_tb [get_filesets sim_1]
set_property xsim.simulate.runtime {all} [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
puts "HW5 project: [file join $project_dir HW5.xpr]"
