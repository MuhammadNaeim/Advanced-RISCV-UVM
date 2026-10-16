`include "instruction_coverage_pkg.sv"
`include "data_coverage_pkg.sv"
`include "reg_file_coverage_pkg.sv"
`include "mul_coverage_pkg.sv"
`include "alu_coverage_pkg.sv"

package env_pkg;
	import uvm_pkg::*;
	import shared_pkg::*;
	import base_pkg::*;
	import instruction_pkg::*;
	import data_pkg::*;
	import reset_pkg::*;
	import debug_pkg::*;
	import reg_file_pkg::*;
	import mul_pkg::*;
	import alu_pkg::*;
	import instruction_coverage_pkg::*;
	import data_coverage_pkg::*;
	import reg_file_coverage_pkg::*;

    `include "shadow_data_memory.sv"

	`include "coverage_collector.sv"
	`include "predictor.sv"
	`include "mul_scoreboard.sv"
	`include "alu_scoreboard.sv"
	`include "mul_pending_q.sv"
	`include "scoreboard.sv"

	`include "virtual_sequencer.sv"

endpackage : env_pkg
