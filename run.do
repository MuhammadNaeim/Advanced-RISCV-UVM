## ============================================================================
## File        : run.do
## Description : QuestaSim / ModelSim simulation script for full RISCV_UVM testbench
## ============================================================================
## Usage:
##   In QuestaSim/ModelSim GUI:
##     do run.do
##
##   From Terminal/PowerShell:
##     vsim -do run.do
##     vsim -c -do run.do                          (batch/command-line mode)
##     vsim -do run.do -g TEST=test_random
## ============================================================================

# ---- Configuration ----
quietly set PROJECT_ROOT "."
quietly set RTL_DIR      "$PROJECT_ROOT/rtl"
quietly set TB_DIR       "$PROJECT_ROOT/tb"
quietly set WORK_LIB     "work"
quietly set TEST         "test_random"

# Allow test override from environment or command line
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
echo " 1. Compiling DUT (CV32E40P Core)..."
echo "============================================================"

vlog -sv -work work \
    +incdir+$RTL_DIR \
    +incdir+$RTL_DIR/package \
    $RTL_DIR/design.sv

echo "============================================================"
echo " 2. Compiling UVM Verification Environment & Top..."
echo "============================================================"

vlog -sv -work work \
    -L mtiUvm \
    +incdir+$RTL_DIR \
    +incdir+$RTL_DIR/package \
    +incdir+$TB_DIR \
    +incdir+$TB_DIR/environment \
    +incdir+$TB_DIR/environment/coverage_packages \
    +incdir+$TB_DIR/virtual_sequences \
    +incdir+$TB_DIR/test \
    +incdir+$TB_DIR/agents/base \
    +incdir+$TB_DIR/agents/instruction \
    +incdir+$TB_DIR/agents/data \
    +incdir+$TB_DIR/agents/reset \
    +incdir+$TB_DIR/agents/debug \
    +incdir+$TB_DIR/agents/Reg_file/tb \
    +incdir+$TB_DIR/agents/mul \
    $TB_DIR/top.sv

echo "============================================================"
echo " 3. Running Simulation with Test: $TEST..."
echo "============================================================"

vsim -lib work top \
    -L mtiUvm \
    -L work \
    +UVM_TESTNAME=$TEST \
    +UVM_VERBOSITY=UVM_MEDIUM \
    +UVM_NO_RELNOTES \
    -voptargs="+acc" \
    -do "
        log -r /*;
        run -all;
        stop
    "
