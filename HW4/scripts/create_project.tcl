# Run from Vivado Tcl Console or: vivado -mode batch -source scripts/Create-Project.tcl
set project_name "HW4_LED_PING_PONG_PRO_V3"
set root_dir [file dirname [file dirname [file normalize [info script]]]]
set project_dir [file join $root_dir vivado_project]
create_project $project_name $project_dir -part xc7z020clg484-1 -force
set_property target_language VHDL [current_project]
set_property simulator_language Mixed [current_project]

add_files [list \
    [file join $root_dir src button_debounce.vhd] \
    [file join $root_dir src HW4_V3.vhd]]
add_files -fileset sim_1 [file join $root_dir sim HW4_tb_V3.vhd]
set_property file_type {VHDL 2008} [get_files [list \
    [file join $root_dir src button_debounce.vhd] \
    [file join $root_dir src HW4_V3.vhd] \
    [file join $root_dir sim HW4_tb_V3.vhd]]]
add_files -fileset constrs_1 [file join $root_dir constraints HW4_EGO_XZ7_V3.xdc]
set_property top HW4_V3 [get_filesets sources_1]
set_property top HW4_tb_V3 [get_filesets sim_1]
set_property xsim.simulate.runtime {all} [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
puts "HW4 project created: $project_dir"
puts "Open vivado_project/$project_name.xpr"
