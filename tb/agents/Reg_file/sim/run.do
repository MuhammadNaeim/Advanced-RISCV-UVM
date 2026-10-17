## ============================================================================
## File        : run.do
## Author      : Mahmoud Saeed Ghamry
## Email       : mahmoudghamry1999@gmail.com
## Date        : September 29, 2026
## Description : QuestaSim / ModelSim run script for cv32e40p Register File UVM Testbench
## ============================================================================
##
## Usage:
##   vsim -do run.do                            # runs default full test
##   vsim -do run.do -g TEST=reg_file_r0_test  # runs specific test
##
## Available tests:
##   reg_file_full_test        (default – all scenarios)
##   reg_file_write_read_test
##   reg_file_r0_test
##   reg_file_dual_write_test
##   reg_file_rdw_test
##   reg_file_random_test
## ============================================================================

# ---- Configuration ----
quietly set DUT_DIR   "../../RI5CY-master/RI5CY-master/rtl"
quietly set TB_DIR    "../tb"
quietly set WORK_LIB  "work"
quietly set TEST      "reg_file_full_test"

# Allow override from command line: vsim -g TEST=<name>
if {[info exists ::env(TEST)]} {
    quietly set TEST $::env(TEST)
}

# ---- Setup work library ----
if {[file exists $WORK_LIB]} {
    vdel -lib $WORK_LIB -all
}
vlib $WORK_LIB
vmap work $WORK_LIB

echo "============================================================"
echo " Compiling DUT..."
echo "============================================================"

# Compile the register file (FF-based)
vlog -sv -work work \
    +incdir+$DUT_DIR \
    $DUT_DIR/cv32e40p_register_file_ff.sv

echo "============================================================"
echo " Compiling Testbench..."
echo "============================================================"

# Compile UVM package and TB (order matters: pkg before tb_top)
vlog -sv -work work \
    +incdir+$TB_DIR \
    -L mtiUvm \
    $TB_DIR/reg_file_if.sv \
    $TB_DIR/reg_file_pkg.sv \
    $TB_DIR/reg_file_tb_top.sv

echo "============================================================"
echo " Running Test: $TEST"
echo "============================================================"

vsim -lib work reg_file_tb_top \
    -L mtiUvm \
    -L work \
    +UVM_TESTNAME=$TEST \
    +UVM_VERBOSITY=UVM_MEDIUM \
    +UVM_NO_RELNOTES \
    -do "
        log -r /*;
        run -all;
        coverage report -file coverage_report.txt -detail;
        stop
    "
