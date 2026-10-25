import instruction_coverage_pkg::*;
import data_coverage_pkg::*;
import reg_file_coverage_pkg::*;
import mul_coverage_pkg::*;
import alu_coverage_pkg::*;

class coverage_collector extends uvm_component;
    `uvm_component_utils(coverage_collector)

    // exports
    uvm_analysis_export#(instruction_seq_item) instr_exp;
    uvm_analysis_export#(data_seq_item)         data_exp;
    uvm_analysis_export#(reg_file_seq_item)       rf_exp;
    uvm_analysis_export#(mul_seq_item)           mul_exp;
    uvm_analysis_export#(alu_seq_item)           alu_exp;

    // fifos
    uvm_tlm_analysis_fifo#(instruction_seq_item) instr_fifo;
    uvm_tlm_analysis_fifo#(data_seq_item)         data_fifo;
    uvm_tlm_analysis_fifo#(reg_file_seq_item)       rf_fifo;
    uvm_tlm_analysis_fifo#(mul_seq_item)           mul_fifo;
    uvm_tlm_analysis_fifo#(alu_seq_item)           alu_fifo;

    // Event to handle the reset interruption
    uvm_analysis_imp#(reset_item, coverage_collector) rst_imp;
    uvm_event rst_event;
    bit in_reset = 0;

    // coverage group instance
    instruction_covgp instr_cg;
    data_covgp         data_cg;
    reg_file_covgp       rf_cg;
    mul_covgp           mul_cg;
    multicycle_hazard_cg mul_haz_cg; 
    div_latency_cg      div_lat_cg;
    multicycle_branch_cg mc_br_cg;
    alu_covgp           alu_cg;

    int unsigned mul_sampled;
    int unsigned alu_sampled;

    function new(string name = "coverage_collector", uvm_component parent=null);
        super.new(name, parent);
        instr_cg = new();
        data_cg  = new();
        mul_cg   = new();
        mul_haz_cg = new();
        div_lat_cg = new();
        mc_br_cg   = new(); 
        alu_cg = new();
        rf_cg    = new();
    endfunction : new

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        instr_exp = new("instr_exp",  this);
        data_exp  = new("data_exp",   this);
        rf_exp    = new("rf_exp",     this);
        mul_exp   = new("mul_exp",    this);
        alu_exp   = new("alu_exp",    this);

        instr_fifo = new("instr_fifo", this);
        data_fifo  = new("data_fifo",  this);
        rf_fifo    = new("rf_fifo",    this);
        mul_fifo   = new("mul_fifo",   this);
        alu_fifo   = new("alu_fifo",   this);

        rst_imp   = new("rst_imp", this);
        rst_event = new("rst_event");

    endfunction : build_phase

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        instr_exp.connect(instr_fifo.analysis_export);
        data_exp.connect(data_fifo.analysis_export);
        rf_exp.connect(rf_fifo.analysis_export);
        mul_exp.connect(mul_fifo.analysis_export);
        alu_exp.connect(alu_fifo.analysis_export);
    endfunction

    virtual task run_phase(uvm_phase phase);
        super.run_phase(phase);

        forever begin
            fork
                fork
                    instr_sample();
                    data_sample();
                    rf_sample();
                    mul_sample();
                    alu_sample();
                join
                begin
                    rst_event.wait_trigger();

                    instr_fifo.flush();
                    data_fifo.flush();
                    mul_fifo.flush();
                    alu_fifo.flush();
                    rf_fifo.flush();

                    `uvm_info("COV_RST", "Coverage FIFOs flushed and state cleared due to reset", UVM_HIGH)
                end
            join_any

            disable fork;
        end
    endtask : run_phase

    protected task instr_sample();
        instruction_seq_item item;
        logic [31:0] inst;
        instr_e op;
        instr_group_e group_op;
        logic signed [31:0] imm;
        logic [4:0] shamt;
        bit rd_used;
        bit rs1_used;
        bit rs2_used;
        bit imm_used;
        bit shamt_used;
        bit prev_was_mulh = 0;         
        instr_e prev_mulh_op;          
        logic [4:0] prev_mulh_rd = 0;  
        int mc_age = 0;                
        instr_e last_mc_op;            
        logic [4:0] last_mc_rd = 0;    

        forever begin
          instr_fifo.get(item);

            if (in_reset) begin
                prev_was_mulh = 0;  
                mc_age        = 0;
                continue;
            end

          inst = item.data;

          op       = decode_instr(inst);
          group_op = classify_group(op);

          rd_used    = has_rd(op);
          rs1_used   = has_rs1(op);
          rs2_used   = has_rs2(op);
          imm_used   = has_imm(op);
          shamt_used = has_shamt(op);

          if (prev_was_mulh && (prev_mulh_rd != 5'd0)) begin
              bit match_rs1 = rs1_used && (inst[19:15] == prev_mulh_rd); 
              bit match_rs2 = rs2_used && (inst[24:20] == prev_mulh_rd); 
              if (match_rs1 || match_rs2) begin                          
                  mul_haz_cg.sample(prev_mulh_op, {match_rs2, match_rs1}); 
              end                                                        
          end                                                            
          prev_was_mulh = (op inside {MULH, MULHSU, MULHU});             
          prev_mulh_op  = op;                                            
          prev_mulh_rd  = inst[11:7];     

          if (mc_age inside {1, 2} && group_op == BRANCH) begin                          
              bit raw_dep = (last_mc_rd != 5'd0) &&                                      
                            ((inst[19:15] == last_mc_rd) || (inst[24:20] == last_mc_rd));
              mc_br_cg.sample(last_mc_op, mc_age, raw_dep);                              
              mc_age = 0;                                                                
          end else if (op inside {MULH, MULHSU, MULHU, DIV, DIVU, REM, REMU}) begin      
              mc_age     = 1;                                                            
              last_mc_op = op;                                                           
              last_mc_rd = inst[11:7];                                                   
          end else if (mc_age == 1) begin                                                
              mc_age = 2;                                                                
          end else begin                                                                 
              mc_age = 0;                                                                
          end         

          imm   = get_imm_value(inst, op);
          shamt = inst[24:20];

          instr_cg.sample(
                inst,
                op,
                group_op,
                imm,
                shamt,
                rd_used,
                rs1_used,
                rs2_used,
                imm_used,
                shamt_used
          );
        end
    endtask : instr_sample

    protected task data_sample();
        data_seq_item item;

        forever begin
            data_fifo.get(item);

            if (in_reset)
            continue;

            data_cg.sample(
                item.addr,
                item.we,
                item.be,
                item.wdata,
                item.rdata
            );
        end
    endtask : data_sample

    protected task mul_sample();
        mul_seq_item item;
        forever begin
            mul_fifo.get(item);
            if (in_reset)
                continue;
            mul_sampled++;
            mul_cg.sample(item.op, item.rs1_val, item.rs2_val, item.result);
            if (item.op inside {DIV, DIVU, REM, REMU}) begin 
                div_lat_cg.sample(item.op, item.latency);    
            end    
        end
    endtask : mul_sample

    protected task alu_sample();
        alu_seq_item item;
        logic [31:0] b;
        forever begin
            alu_fifo.get(item);
            if(in_reset) continue;
            if($isunknown(item.result)) continue;
            b=(item.instr.raw[6:0]==7'h13) ?
                {{20{item.instr.raw[31]}},item.instr.raw[31:20]} : item.rs2_val;
            alu_sampled++;
            alu_cg.sample(item.op,item.rs1_val,b,item.result,item.cmp_result,item.instr.r_type.rd);
        end
    endtask

    virtual function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("ALU_COV",$sformatf("Sampled=%0d coverage=%0.2f%%",alu_sampled,alu_cg.get_inst_coverage()),UVM_LOW)
        `uvm_info("MUL_COV", $sformatf("Sampled=%0d mul_cg=%0.2f%% mul_haz_cg=%0.2f%% div_lat_cg=%0.2f%% mc_br_cg=%0.2f%%", mul_sampled, mul_cg.get_inst_coverage(), 
                               mul_haz_cg.get_inst_coverage(), div_lat_cg.get_inst_coverage(), mc_br_cg.get_inst_coverage()), UVM_LOW)   
    endfunction : report_phase

    protected task rf_sample();
        reg_file_seq_item item;

        forever begin
            rf_fifo.get(item);

            if (in_reset)
                continue;

            rf_cg.sample(
                item.we_a,
                item.waddr_a,
                item.wdata_a,
                item.we_b,
                item.waddr_b,
                item.wdata_b,
                item.raddr_a,
                item.rdata_a,
                item.raddr_b,
                item.rdata_b,
                item.raddr_c,
                item.rdata_c
            );
        end
    endtask : rf_sample

    virtual function void write(reset_item rst_item);
        instr_fifo.flush();
        data_fifo.flush();
        mul_fifo.flush();
        alu_fifo.flush();
        rf_fifo.flush();

        if (rst_item.reset_state == 1'b0) begin
            rst_event.trigger();
            in_reset = 1;
        end
        else
            in_reset = 0;

    endfunction

endclass : coverage_collector
