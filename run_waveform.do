vdel -all
vlib work
vmap work work
vlog -sv simulation_sources/top.sv design_sources/*.v
vsim top +MEMFILE=scripts/p1.mem

add wave /top/clk
add wave /top/reset

add wave -group control -position end sim:/top/dut_/Control/*
add wave -group alu -position end sim:top/dut_/ALU/*
add wave -group dut_signals -position end sim:top/dut_/*
add wave -group reg_bank -position end sim:top/dut_/Register_bank/*
add wave -group reg_bank -position end sim:top/dut_/Register_bank/registers

run -all

wave zoom full

