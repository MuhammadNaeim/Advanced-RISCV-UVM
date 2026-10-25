`uvm_analysis_imp_decl(_alu_act)
`uvm_analysis_imp_decl(_alu_exp)

`uvm_analysis_imp_decl(_main_alu_act)
`uvm_analysis_imp_decl(_main_alu_exp)


class alu_scoreboard extends uvm_scoreboard;
  `uvm_component_utils(alu_scoreboard)
  uvm_analysis_imp_alu_act#(alu_seq_item,alu_scoreboard) alu_act_exp;
  uvm_analysis_imp_alu_exp#(alu_seq_item,alu_scoreboard) alu_exp_exp;
  uvm_analysis_imp_rst#(reset_item,alu_scoreboard) rst_imp;

  uvm_analysis_imp_main_alu_act #(alu_seq_item, scoreboard) alu_act_imp;
  uvm_analysis_imp_main_alu_exp #(alu_seq_item, scoreboard) alu_exp_imp;

  

alu_seq_item alu_actual_q[$];
alu_seq_item alu_expected_q[$];

int unsigned alu_correct;
int unsigned alu_error;
  
  alu_seq_item actual[$],expected[$];
  int unsigned correct,error;
  function new(string name="alu_scoreboard",uvm_component parent=null); super.new(name,parent); endfunction
  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    alu_act_exp=new("alu_act_exp",this); alu_exp_exp=new("alu_exp_exp",this); rst_imp=new("rst_imp",this);

    alu_act_imp = new("alu_act_imp", this);
    alu_exp_imp = new("alu_exp_imp", this);

    
  endfunction
  virtual function void write_alu_act(alu_seq_item t);
    alu_seq_item copy;
    if(!$cast(copy,t.clone())) `uvm_fatal("ALU_COPY","Clone failed")
    actual.push_back(copy); check_pairs();
  endfunction
  virtual function void write_alu_exp(alu_seq_item t);
    alu_seq_item copy;
    if(!$cast(copy,t.clone())) `uvm_fatal("ALU_COPY","Clone failed")
    expected.push_back(copy); check_pairs();
  endfunction
  protected function void check_pairs();
    alu_seq_item a,e;
    bit match;
    while(actual.size()!=0 && expected.size()!=0) begin
      a=actual.pop_front(); e=expected.pop_front();
      match=e.prediction_valid && (a.instr.raw===e.instr.raw) && (a.pc===e.pc) &&
        (a.op==e.op) && (a.result===e.result);
      if(alu_model_pkg::is_branch(a.op)) begin
        match &= (a.cmp_result===e.cmp_result) && (a.wb_we===1'b0);
        match &= (a.jump_target===e.jump_target);
      end else begin
        match &= (a.wb_we===e.wb_we) && (a.wb_waddr===e.wb_waddr) && (a.wb_data===e.wb_data);
        if(alu_model_pkg::is_jump(a.op))
          match &= ((a.jump_target&32'hffff_fffe)===e.jump_target);
      end
      if(match) correct++;
      else begin
        error++;
        `uvm_error("ALU_FAIL",$sformatf("Actual: %s\nExpected: %s",a.convert2string(),e.convert2string()))
      end
    end
  endfunction
  virtual function void write_rst(reset_item t);
    if(t.reset_state===1'b0) begin actual.delete(); expected.delete(); end
    alu_actual_q.delete();
    alu_expected_q.delete();
  endfunction
  virtual function void check_phase(uvm_phase phase);
    super.check_phase(phase); check_pairs();
    if(actual.size()!=0 || expected.size()!=0)
      `uvm_error("ALU_PENDING",$sformatf("Unpaired actual=%0d expected=%0d",actual.size(),expected.size()))
    if(correct+error==0) `uvm_warning("ALU_EMPTY","No ALU/control operation checked")
  endfunction
  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    
    `uvm_info("ALU_SCB",$sformatf("Checked=%0d PASS=%0d FAIL=%0d",correct+error,correct,error),UVM_LOW)
    `uvm_info(
    "MAIN_ALU_SUMMARY",
    $sformatf(
        "ALU Checked=%0d PASS=%0d FAIL=%0d",
        alu_correct + alu_error,
        alu_correct,
        alu_error
    ),
    UVM_NONE
)
  endfunction


  virtual function void write_main_alu_act(alu_seq_item item);
    alu_seq_item copied_item;

    if (!$cast(copied_item, item.clone()))
        `uvm_fatal("ALU_COPY", "Failed to clone actual ALU item")

    alu_actual_q.push_back(copied_item);
    alu_check_pairs();
endfunction

virtual function void write_main_alu_exp(alu_seq_item item);
    alu_seq_item copied_item;

    if (!$cast(copied_item, item.clone()))
        `uvm_fatal("ALU_COPY", "Failed to clone expected ALU item")

    alu_expected_q.push_back(copied_item);
    alu_check_pairs();
endfunction

protected function void alu_check_pairs();
    alu_seq_item a;
    alu_seq_item e;
    bit matched;

    while ((alu_actual_q.size() != 0) &&
           (alu_expected_q.size() != 0)) begin

        a = alu_actual_q.pop_front();
        e = alu_expected_q.pop_front();

        matched =
            (e.prediction_valid === 1'b1) &&
            (a.instr.raw === e.instr.raw) &&
            (a.pc        === e.pc) &&
            (a.op        === e.op) &&
            (a.result    === e.result);

        if (alu_model_pkg::is_branch(a.op)) begin
            matched &= (
                (a.cmp_result  === e.cmp_result) &&
                (a.jump_target === e.jump_target) &&
                (a.wb_we       === 1'b0)
            );
        end
        else begin
            matched &= (
                (a.wb_we    === e.wb_we) &&
                (a.wb_waddr === e.wb_waddr) &&
                (a.wb_data  === e.wb_data)
            );

            if (alu_model_pkg::is_jump(a.op)) begin
                matched &= (
                    (a.jump_target & 32'hFFFF_FFFE)
                    === e.jump_target
                );
            end
        end

        if (matched) begin
            alu_correct++;
        end
        else begin
            alu_error++;
            `uvm_error(
                "MAIN_ALU_FAIL",
                $sformatf(
                    "Actual: %s\nExpected: %s",
                    a.convert2string(),
                    e.convert2string()
                )
            )
        end
    end
endfunction

virtual function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    alu_check_pairs();

    if ((alu_actual_q.size() != 0) ||
        (alu_expected_q.size() != 0)) begin
        `uvm_error(
            "MAIN_ALU_PENDING",
            $sformatf(
                "Unpaired actual=%0d expected=%0d",
                alu_actual_q.size(),
                alu_expected_q.size()
            )
        )
    end

    if ((alu_correct + alu_error) == 0)
        `uvm_warning("MAIN_ALU_EMPTY", "No ALU operation checked")
endfunction

      
  
endclass
