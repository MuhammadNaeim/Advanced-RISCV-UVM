package mul_coverage_pkg; 
  import shared_pkg::*; 

    covergroup mul_covgp with function sample( 
        input instr_e      op, 
        input logic [31:0] rs1_val, 
        input logic [31:0] rs2_val, 
        input logic [31:0] result 
    ); 

        option.per_instance = 1; 

        cp_op : coverpoint op { 
            bins mul    = {MUL}; 
            bins mulh   = {MULH}; 
            bins mulhsu = {MULHSU}; 
            bins mulhu  = {MULHU}; 
            bins div    = {DIV}; 
            bins divu   = {DIVU}; 
            bins rem    = {REM}; 
            bins remu   = {REMU}; 
        } 

        cp_rs1_class : coverpoint rs1_val { 
            bins zero      = {32'h0000_0000}; 
            bins one       = {32'h0000_0001}; 
            bins pos_other = {[32'h0000_0002 : 32'h7FFF_FFFE]}; 
            bins max_pos   = {32'h7FFF_FFFF}; 
            bins min_neg   = {32'h8000_0000}; 
            bins neg_other = {[32'h8000_0001 : 32'hFFFF_FFFE]}; 
            bins minus_one = {32'hFFFF_FFFF}; 
        } 
        cp_rs2_class : coverpoint rs2_val { 
            bins zero      = {32'h0000_0000}; 
            bins one       = {32'h0000_0001}; 
            bins pos_other = {[32'h0000_0002 : 32'h7FFF_FFFE]}; 
            bins max_pos   = {32'h7FFF_FFFF}; 
            bins min_neg   = {32'h8000_0000}; 
            bins neg_other = {[32'h8000_0001 : 32'hFFFF_FFFE]}; 
            bins minus_one = {32'hFFFF_FFFF}; 
        } 

        cp_rs1_sign : coverpoint rs1_val { 
            bins zero      = {32'h0000_0000}; 
            bins msb_clear = {[32'h0000_0001 : 32'h7FFF_FFFF]}; 
            bins msb_set   = {[32'h8000_0000 : 32'hFFFF_FFFF]}; 
        } 
        cp_rs2_sign : coverpoint rs2_val { 
            bins zero      = {32'h0000_0000}; 
            bins msb_clear = {[32'h0000_0001 : 32'h7FFF_FFFF]}; 
            bins msb_set   = {[32'h8000_0000 : 32'hFFFF_FFFF]}; 
        } 

        cp_rs1_extreme : coverpoint rs1_val { 
            bins max_pos   = {32'h7FFF_FFFF}; 
            bins min_neg   = {32'h8000_0000}; 
            bins minus_one = {32'hFFFF_FFFF}; 
        } 
        cp_rs2_extreme : coverpoint rs2_val { 
            bins max_pos   = {32'h7FFF_FFFF}; 
            bins min_neg   = {32'h8000_0000}; 
            bins minus_one = {32'hFFFF_FFFF}; 
        } 

        cp_result : coverpoint result { 
            bins zero     = {32'h0000_0000}; 
            bins all_ones = {32'hFFFF_FFFF}; 
            bins other    = {[32'h0000_0001 : 32'hFFFF_FFFE]}; 
        } 

        cx_op_sign      : cross cp_op, cp_rs1_sign, cp_rs2_sign; 
        cx_op_rs1_class : cross cp_op, cp_rs1_class; 
        cx_op_rs2_class : cross cp_op, cp_rs2_class; 
        cx_op_extremes  : cross cp_op, cp_rs1_extreme, cp_rs2_extreme; 

        cx_op_result    : cross cp_op, cp_result { 
            ignore_bins mulhu_all_ones = binsof(cp_op.mulhu) && binsof(cp_result.all_ones); 
        } 

    endgroup : mul_covgp 

     covergroup multicycle_hazard_cg with function sample( 
        input instr_e     producer_op,                    
        input bit [1:0]   raw_dep_slot                    
    );                                                    
        option.per_instance = 1;                          
        cp_mulh_op : coverpoint producer_op {             
            bins mulh   = {MULH};                         
            bins mulhsu = {MULHSU};                       
            bins mulhu  = {MULHU};                        
        }                                                 
        cp_raw_slot : coverpoint raw_dep_slot {           
            bins dep_rs1  = {2'b01};                      
            bins dep_rs2  = {2'b10};                      
            bins dep_both = {2'b11};                      
        }                                                 

        cx_mulh_raw_hazard : cross cp_mulh_op, cp_raw_slot; 
    endgroup : multicycle_hazard_cg    

  covergroup div_latency_cg with function sample(       
        input instr_e      op,                            
        input int unsigned latency                        
    );                                                    
        option.per_instance = 1;                          
        cp_div_op : coverpoint op {                       
            bins div  = {DIV};                            
            bins divu = {DIVU};                           
            bins rem  = {REM};                            
            bins remu = {REMU};                           
        }                                                 
        cp_latency : coverpoint latency {                 
            bins lat_3     = {3};                         
            bins lat_4_10  = {[4:10]};                    
            bins lat_11_20 = {[11:20]};                   
            bins lat_21_34 = {[21:34]};                   
            bins lat_35    = {35};                        
        }                                                 
        cx_div_latency : cross cp_div_op, cp_latency;     
    endgroup : div_latency_cg 
  covergroup multicycle_branch_cg with function sample( 
        input instr_e mc_op,                              
        input int     br_dist,                            
        input bit     has_raw                             
    );                                                    
        option.per_instance = 1;                          
        cp_mc_op : coverpoint mc_op {                     
            bins mulh   = {MULH};                         
            bins mulhsu = {MULHSU};                       
            bins mulhu  = {MULHU};                        
            bins div    = {DIV};                          
            bins divu   = {DIVU};                         
            bins rem    = {REM};                          
            bins remu   = {REMU};                         
        }                                                 
        cp_br_dist : coverpoint br_dist {                 
            bins dist_1 = {1};                            
            bins dist_2 = {2};                            
        }                                                 
        cp_has_raw : coverpoint has_raw {                 
            bins no_raw  = {1'b0};                        
            bins with_raw = {1'b1};                       
        }                                                 

        cx_mc_branch : cross cp_mc_op, cp_br_dist, cp_has_raw; 
    endgroup : multicycle_branch_cg   

endpackage : mul_coverage_pkg 
