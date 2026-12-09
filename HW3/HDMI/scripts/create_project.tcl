# Create the EGO-XZ7 V1.2 HDMI V9 project in Vivado 2026.1.
set script_dir [file dirname [file normalize [info script]]]
set root_dir   [file normalize [file join $script_dir ..]]
set project_dir [file join $root_dir vivado_project]
file mkdir $project_dir
create_project HW3_HDMI_EGO_XZ7_RGB_BARS_V9 $project_dir -part xc7z020clg484-1 -force
set_property target_language VHDL [current_project]
set_property simulator_language Mixed [current_project]
add_files -norecurse [list \
    [file join $root_dir src ADV7511_INIT.vhd] \
    [file join $root_dir src HW3_HDMI_TOP.vhd]]
add_files -fileset constrs_1 -norecurse [file join $root_dir constraints EGO_XZ7_HDMI.xdc]
set testbench [file join $root_dir sim HW3_HDMI_TOP_tb.vhd]
add_files -fileset sim_1 -norecurse $testbench
set_property file_type {VHDL 2008} [get_files $testbench]
set_property top HW3_HDMI_TOP [get_filesets sources_1]
set_property top HW3_HDMI_TOP_tb [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
puts "Project created: $project_dir"
puts "Top module: HW3_HDMI_TOP | Part: xc7z020clg484-1"
