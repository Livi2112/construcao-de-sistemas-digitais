# Uso, na pasta do projeto:  vivado -mode batch -source sim/run_sim.tcl
create_project -force simprj ./simprj
add_files [glob src/*.sv]
add_files -fileset sim_1 sim/tb_temp_monitor.sv
set_property top temp_monitor [current_fileset]
set_property top tb_temp_monitor [get_filesets sim_1]
set_property -name {xsim.simulate.runtime} -value {all} -objects [get_filesets sim_1]
update_compile_order -fileset sim_1
launch_simulation
close_project
