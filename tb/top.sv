`include "test_pkg.sv"
`include "alu_mul_bind.sv"
`include "alu_bind.sv"

import uvm_pkg::*;
import shared_pkg::*;
import test_pkg::*;
import reset_pkg::*;
import instruction_pkg::*;
import data_pkg::*;
import debug_pkg::*;
import reg_file_pkg::*;

module top;
	logic clk;
	logic fetch_enable_i = 1'b0;

	// interfaces
	instruction_if instr_if(clk, fetch_enable_i);
	data_if 	    data_if(clk);
	reset_if         rst_if(clk);
	debug_if         dbg_if(clk);
	reg_file_if      rf_if(clk, rst_if.rst_n);
	alu_mul_bind     mul_bind ();
    alu_bind         alu_bind_inst();

	// dut instance
	cv32e40p_top #(
	    .FPU                      ( 0 ),
	    .FPU_ADDMUL_LAT           ( 0 ),
	    .FPU_OTHERS_LAT           ( 0 ),
	    .ZFINX                    ( 0 ),
	    .COREV_PULP               ( 0 ),
	    .COREV_CLUSTER            ( 0 ),
	    .NUM_MHPMCOUNTERS         ( 1 )
	) u_core (
	    // Clock and reset
	    .rst_ni                   (rst_if.rst_n),
	    .clk_i                    (clk),
	    .scan_cg_en_i             (1'b0),

	    // Special control signals
	    .fetch_enable_i           (fetch_enable_i),
	    .pulp_clock_en_i          (1'b0),
	    .core_sleep_o             (),

	    // Configuration
	    .boot_addr_i              (0),
	    .mtvec_addr_i             (0),
	    .dm_halt_addr_i           (0),
	    .dm_exception_addr_i      (0),
	    .hart_id_i                (0),

	    // Instruction memory interface
	    .instr_addr_o             (instr_if.instr_addr_o),
	    .instr_req_o              (instr_if.instr_req_o),
	    .instr_gnt_i              (instr_if.instr_gnt_i),
	    .instr_rvalid_i           (instr_if.instr_rvalid_i),
	    .instr_rdata_i            (instr_if.instr_rdata_i),

	    // Data memory interface
	    .data_addr_o              (data_if.data_addr_o),
	    .data_req_o               (data_if.data_req_o),
	    .data_gnt_i               (data_if.data_gnt_i),
	    .data_we_o                (data_if.data_we_o),
	    .data_be_o                (data_if.data_be_o),
	    .data_wdata_o             (data_if.data_wdata_o),
	    .data_rvalid_i            (data_if.data_rvalid_i),
	    .data_rdata_i             (data_if.data_rdata_i),

	     // Interrupt interface
	    .irq_i                    (dbg_if.irq_i),
	    .irq_ack_o                (dbg_if.irq_ack_o),
	    .irq_id_o                 (dbg_if.irq_id_o),

	    // Debug interface
	    .debug_req_i              (dbg_if.debug_req_i),
	    .debug_havereset_o        (dbg_if.debug_havereset_o),
	    .debug_running_o          (dbg_if.debug_running_o),
	    .debug_halted_o           (dbg_if.debug_halted_o)
	);

	// assertions binding
	bind u_core instruction_sva instr_asrt(instr_if.ASSERT, rst_if.rst_n);
	bind u_core data_sva data_asrt(data_if.ASSERT, rst_if.rst_n);
	bind u_core mul_sva mul_asrt(u_core.core_i.alu_mul_bind_i.mul_if.ASSERT, rst_if.rst_n);

	// Tap internal Register File signals to rf_if
	assign rf_if.scan_cg_en_i = u_core.core_i.id_stage_i.register_file_i.scan_cg_en_i;

	// Read port a
	assign rf_if.raddr_a_i    = u_core.core_i.id_stage_i.register_file_i.raddr_a_i;
	assign rf_if.rdata_a_o    = u_core.core_i.id_stage_i.register_file_i.rdata_a_o;

	// Read port b
	assign rf_if.raddr_b_i    = u_core.core_i.id_stage_i.register_file_i.raddr_b_i;
	assign rf_if.rdata_b_o    = u_core.core_i.id_stage_i.register_file_i.rdata_b_o;

	// Read port c
	assign rf_if.raddr_c_i    = u_core.core_i.id_stage_i.register_file_i.raddr_c_i;
	assign rf_if.rdata_c_o    = u_core.core_i.id_stage_i.register_file_i.rdata_c_o;

	// Write port a
	assign rf_if.waddr_a_i    = u_core.core_i.id_stage_i.register_file_i.waddr_a_i;
	assign rf_if.wdata_a_i    = u_core.core_i.id_stage_i.register_file_i.wdata_a_i;
	assign rf_if.we_a_i       = u_core.core_i.id_stage_i.register_file_i.we_a_i;

	// Write port b
	assign rf_if.waddr_b_i    = u_core.core_i.id_stage_i.register_file_i.waddr_b_i;
	assign rf_if.wdata_b_i    = u_core.core_i.id_stage_i.register_file_i.wdata_b_i;
	assign rf_if.we_b_i       = u_core.core_i.id_stage_i.register_file_i.we_b_i;

	// Dump waveforms
	// initial begin
	// 	$dumpfile("waves.vcd");
	// 	$vcdpluson;
	// 	$dumpvars(0, top);
	// end

	initial begin
		// set interfaces before starting UVM
		uvm_config_db#(virtual instruction_if)::set(null, "uvm_test_top", "instr_vif",instr_if);
		uvm_config_db#(virtual data_if)::set(null, "uvm_test_top", "data_vif",data_if);
		uvm_config_db#(virtual reset_if)::set(null, "uvm_test_top", "rst_vif", rst_if);
		uvm_config_db#(virtual debug_if)::set(null, "uvm_test_top", "dbg_vif", dbg_if);
		uvm_config_db#(virtual reg_file_if)::set(null, "uvm_test_top", "rf_vif", rf_if);
		uvm_config_db#(virtual alu_mul_if)::set(null, "uvm_test_top", "alu_mul_vif", u_core.core_i.alu_mul_bind_i.mul_if);

		fork
			reset();
            exercise_fetch_enable();
			run_test("test_misaligned");
		join

	end

	// clock generation
	initial begin
		clk = 0;
		forever #(T/2) clk = !clk;
	end

	// reset task
	task reset();
		rst_if.rst_n <= 1'b0;
		repeat(3) @(posedge clk);
		rst_if.rst_n <= 1'b1;
	endtask : reset

	task automatic exercise_fetch_enable();
		forever begin
			@(posedge rst_if.rst_n);

			repeat (2) begin
				@(negedge clk);
				if (instr_if.instr_req_o) begin
					$error("Instruction fetch started while fetch_enable_i was low");
				end
			end

			if (rst_if.rst_n) begin
				@(negedge clk);
				fetch_enable_i = 1'b1;
				@(negedge clk);
				fetch_enable_i = 1'b0;

				fork
					begin
						wait (instr_if.instr_req_o && instr_if.instr_gnt_i);
						$display("fetch_enable_i pulse enabled instruction fetch at %0t", $time);
					end
					begin
						@(negedge rst_if.rst_n);
					end
				join_any
				disable fork;
			end
		end
	endtask : exercise_fetch_enable

endmodule
