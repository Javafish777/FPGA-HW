set root [file normalize [file join [file dirname [info script]] ..]]
set package_file [file join $root rtl pong_pkg.sv]
set rtl_files [list $package_file]
foreach rtl_file [lsort [glob -directory [file join $root rtl] *.sv]] {
    if {$rtl_file ne $package_file} {
        lappend rtl_files $rtl_file
    }
}

set name HW6
set project_dir [file join $root build vivado]
set project_file [file join $project_dir $name.xpr]
if {[file exists $project_file]} {
    puts "Existing project: $project_file"
    return
}

create_project $name $project_dir -part xc7z020clg484-1
add_files -norecurse -fileset sources_1 $rtl_files
add_files -norecurse -fileset constrs_1 [file join $root constraints ego_xz7.xdc]
add_files -norecurse -fileset sim_1 [file join $root sim tb_pong.sv]
set_property top ego_xz7_pong [get_filesets sources_1]
set_property top tb_pong [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
close_project
puts "Created project: $project_file"
