`include "alu_mul_if.sv" 
`include "mul_sva.sv"

package mul_pkg; 
	import uvm_pkg::*; 
	import shared_pkg::*; 
	import base_pkg::*; 

	`include "uvm_macros.svh" 

	`include "mul_seq_item.sv" 

	`include "mul_agent_config.sv" 

	`include "mul_monitor.sv" 

	`include "mul_agent.sv"
endpackage : mul_pkg 
