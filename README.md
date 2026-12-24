# Advanced RISC-V UVM Verification Environment

A SystemVerilog/UVM-based verification environment for the **CV32E40P RISC-V processor core**. The project focuses on exercising the core through its instruction and data interfaces, checking observable behavior against reference models, and collecting functional coverage across key design blocks.

> **Project status:** The repository contains the RTL, UVM testbench, sequences, scoreboards, coverage models, and assertions. Simulator setup, exact compile/run commands, and measured regression/coverage results are not yet documented in this repository. These will be added after the simulation flow and results are confirmed.

## Overview

The testbench instantiates `cv32e40p_top` and drives it through instruction, data, reset, and debug interfaces. It also observes selected internal structures—including the register file and ALU/multiply datapaths—using dedicated interfaces and bind modules.

The DUT is instantiated with the following configuration in `tb/top.sv`:

| Parameter | Configuration |
|---|---:|
| `FPU` | `0` |
| `FPU_ADDMUL_LAT` | `0` |
| `FPU_OTHERS_LAT` | `0` |
| `ZFINX` | `0` |
| `COREV_PULP` | `0` |
| `COREV_CLUSTER` | `0` |
| `NUM_MHPMCOUNTERS` | `1` |

## Verification environment

The environment is built around reusable UVM agents, a virtual sequencer, a predictor, scoreboards, and a centralized coverage collector.

### UVM agents

| Agent | Role |
|---|---|
| Instruction | Drives instruction-side transactions to the core |
| Data | Drives data-side transactions and memory responses |
| Reset | Controls reset activity |
| Debug | Drives debug and interrupt-related inputs |
| Register file | Passively observes internal register-file activity |
| ALU | Passively monitors ALU activity through a bound interface |
| Multiply | Passively monitors multiply activity through a bound interface |

### Reference models and checking

- **Predictor:** Decodes observed instructions and predicts expected data-memory, register-file, ALU, and multiply behavior.
- **Shadow data memory:** Maintains a reference memory model used by the predictor for load/store operations.
- **Scoreboards:** Compare observed activity with predicted transactions. Dedicated ALU, multiply, and register-file scoreboards are also present.
- **Coverage collector:** Receives monitored transactions and samples the functional coverage models.

### Assertions and functional coverage

The repository includes assertion modules for instruction, data, ALU, and multiply-related behavior.

Functional coverage packages are provided for:

- Instruction activity
- Data / load-store activity
- Register-file activity
- ALU operations
- Multiply operations

Coverage models and assertions are implemented in the testbench; coverage closure and assertion pass/fail results should be reported only after running and reviewing the corresponding simulations.

## Test scenarios

The test package currently includes the following test classes and associated virtual sequences:

| Test | Main purpose |
|---|---|
| `test_random` | Randomized instruction and data activity |
| `test_corner` | Load/store corner scenarios |
| `test_misaligned` | Misaligned load/store scenarios |
| `test_error` | Error/illegal-instruction injection using an instruction-item type override |
| `test_mul` | Multiply-focused scenarios |
| `test_div` | Divide-focused scenarios |
| `test_multicycle_branch` | Control-flow and multi-cycle branch scenarios |
| `test_obi_waitstate` | Instruction/data interface wait-state scenarios |
| `test_obi_stall_stress` | Interface stall-stress scenarios |

The testbench also contains directed/random sequence implementations for LSU corner cases, misaligned accesses, multiply/divide operations, control-flow mixes, and OBI wait-state/stall behavior.

**Note:** The presence of a test class or sequence in the source tree does not by itself establish that the test has passed. Regression status and per-test results will be added when supported by simulation logs.

## Architecture

The repository includes a testbench architecture image:

![Testbench architecture](tb_arch.png)

The top-level testbench is `tb/top.sv`. It instantiates the DUT, connects the interfaces, binds assertion modules, exposes selected internal register-file signals, configures virtual interfaces through `uvm_config_db`, and starts the selected UVM test.

## Repository structure

```text
.
├── rtl/
│   ├── package/                 # RTL packages
│   └── ...                      # CV32E40P RTL source files
│
├── tb/
│   ├── agents/
│   │   ├── instruction/
│   │   ├── data/
│   │   ├── reset/
│   │   ├── debug/
│   │   ├── Reg_file/
│   │   ├── alu/
│   │   ├── mul/
│   │   └── base/
│   ├── assertions/              # SVA modules and bind-related checks
│   ├── environment/
│   │   ├── coverage_packages/
│   │   ├── predictor.sv
│   │   ├── scoreboard.sv
│   │   └── ...
│   ├── sequences/               # Reusable and virtual sequences
│   ├── test/                    # UVM tests and test package
│   ├── shared_pkg.sv
│   └── top.sv
│
└── tb_arch.png                  # Testbench architecture diagram
```

## Simulation

The current repository snapshot does not include a top-level Makefile, simulator compile file list, or a documented regression script. Therefore, exact compile and run commands are intentionally not provided here rather than guessing simulator-specific commands.

To reproduce a simulation, the setup will need:

1. A SystemVerilog simulator with UVM support.
2. The required UVM library and simulator-specific compile options.
3. The RTL and testbench source files compiled in the correct package/dependency order.
4. `tb/top.sv` selected as the simulation top.
5. A UVM test selected through the simulator's test-name mechanism or the testbench's current `run_test` configuration.

The current `tb/top.sv` calls `run_test("test_corner")` directly. This should be made configurable as part of the simulation-flow improvements.

## Current limitations and planned improvements

- Add a reproducible simulator setup and documented compile/run commands.
- Make test selection configurable from the command line.
- Add a regression script with per-test logs and deterministic seed reporting.
- Publish verified test results and functional coverage summaries.
- Review scoreboard comparison and end-of-test checks to ensure failures cannot be silently counted as passes.
- Document assertion intent and coverage goals.
- Add CI checks for source formatting, compile/lint, and regression execution where the toolchain permits.

## Contributing

Contributions and improvements are welcome. For substantial changes, use a dedicated branch and submit a pull request with:

- A concise description of the change.
- The tests or checks performed.
- Relevant logs or coverage evidence.
- Any known limitations.

## Acknowledgements and source licensing

The RTL contains source-level copyright and licensing notices, including Solderpad Hardware License, Version 0.51 notices in the CV32E40P source files. Preserve the original notices when modifying or redistributing those files, and review the applicable upstream project licensing terms before publishing changes.

---

**Maintainer:** [Muhammad Naeim](https://github.com/MuhammadNaeim)
