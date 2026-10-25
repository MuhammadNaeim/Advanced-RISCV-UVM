`include "shared_pkg.sv"
`include "base_pkg.sv"
`include "instruction_pkg.sv"
`include "data_pkg.sv"
`include "reset_pkg.sv"
`include "debug_pkg.sv"
`include "mul_pkg.sv"
`include "alu_pkg.sv"
`include "reg_file_pkg.sv"
`include "env_pkg.sv"

package test_pkg;
	import uvm_pkg::*;
	import shared_pkg::*;
	import env_pkg::*;
	import base_pkg::*;
	import instruction_pkg::*;
	import data_pkg::*;
	import reset_pkg::*;
	import debug_pkg::*;
	import reg_file_pkg::*;
	import mul_pkg::*;
	import alu_pkg::*;

	`include "uvm_macros.svh"

	`include "lsu_corner_seq.sv"
	`include "lsu_misaligned_seq.sv"
	`include "random_seq.sv"
	`include "mul_seq.sv"
	`include "div_seq.sv"
	`include "div_corner_seq.sv"
	`include "obi_waitstate_seq.sv"
	`include "obi_stall_stress_seq.sv"
	`include "ctrl_mix_seq.sv"

	`include "virtual_seq_base.sv"
	`include "virtual_seq_random.sv"
	`include "virtual_seq_corner.sv"
	`include "virtual_seq_misaligned.sv"
	`include "virtual_seq_mul.sv" 
	`include "virtual_seq_div.sv" 
	`include "virtual_seq_obi_waitstate.sv"
	`include "virtual_seq_multicycle_branch.sv"
	`include "virtual_seq_obi_stall_stress.sv" 

	`include "environment.sv"

	`include "test_base.sv"
	`include "test_random.sv"
	`include "test_corner.sv"
	`include "test_error.sv"
	`include "test_misaligned.sv"
	`include "test_mul.sv" 
	`include "test_div.sv" 
	// `include "test_div_corner.sv" 
	`include "test_multicycle_branch.sv"
	`include "test_obi_waitstate.sv"
	`include "test_obi_stall_stress.sv"
	`include "test_error.sv"

endpackage : test_pkg
