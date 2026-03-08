vdel -all
vlib work
vmap work work

vlog -sv simulation_sources/top.sv design_sources/*.v 
vsim -c top

run -all
quit -f