# RV32I Five-Stage Pipelined Processor

A synthesizable, modular RISC-V processor core in **SystemVerilog**: a classic five-stage pipeline with data forwarding, load-use stalling, branch/jump flushing, and separate instruction and data memories. Verified with directed module-level and integration testbenches in Vivado XSim.

<p align="center">
  <strong>Computer Architecture · RTL Design · Digital Systems · Processor Verification</strong>
</p>

---

## Overview

This project implements a 32-bit RISC-V processor based on the RV32I base integer instruction set.

The processor uses a classic five-stage pipeline:

1. **IF — Instruction Fetch**
2. **ID — Instruction Decode and Register Read**
3. **EX — Execute and Branch Resolution**
4. **MEM — Data Memory Access**
5. **WB — Register Write-Back**

Beyond a basic pipelined datapath, the design includes the mechanisms needed to keep execution correct in the presence of data and control dependencies.

### Key features

- 32-bit RISC-V datapath with a modular SystemVerilog architecture.
- Five-stage instruction pipeline.
- Separate instruction and data memories (Harvard architecture).
- 32 × 32-bit integer register file with a hardwired-zero register.
- Arithmetic and logical execution unit.
- Immediate generation for I, S, B, U, and J instruction formats.
- Conditional branch evaluation for signed and unsigned comparisons.
- EX/MEM and MEM/WB data forwarding.
- Load-use hazard detection and pipeline stalling.
- Branch and jump redirection with pipeline flushing.
- Byte, halfword, and word memory operations.
- Signed and unsigned load operations.
- Module-level and integration-level testbenches.

---

## Architecture

### Five-stage pipeline

Pipeline registers hold intermediate data and control signals between consecutive stages.

```mermaid
flowchart LR
    IF["IF<br/>Instruction Fetch"]
    ID["ID<br/>Decode & Register Read"]
    EX["EX<br/>Execute & Branch"]
    MEM["MEM<br/>Memory Access"]
    WB["WB<br/>Write Back"]

    IF --> R1["IF/ID"]
    R1 --> ID
    ID --> R2["ID/EX"]
    R2 --> EX
    EX --> R3["EX/MEM"]
    R3 --> MEM
    MEM --> R4["MEM/WB"]
    R4 --> WB

    WB -. "Register File Write" .-> ID
```

### Stage responsibilities

| Stage | Name               | Main operations                                                                                          |
| ----- | ------------------ | -------------------------------------------------------------------------------------------------------- |
| IF    | Instruction Fetch  | Fetch instruction using the program counter; calculate sequential PC; handle redirects.                  |
| ID    | Instruction Decode | Decode opcode and function fields; read source registers; generate immediate and control signals.        |
| EX    | Execute            | Perform ALU operations; evaluate branches; calculate branch and jump targets; select forwarded operands. |
| MEM   | Memory Access      | Execute load and store operations using the data memory.                                                 |
| WB    | Write-Back         | Select ALU result or load data and write the result into the destination register.                       |

### Pipeline registers

| Pipeline register | Information transferred                                                                 |
| ----------------- | --------------------------------------------------------------------------------------- |
| IF/ID             | Instruction and program counter                                                         |
| ID/EX             | PC, source operands, immediate, register addresses, function fields and control signals |
| EX/MEM            | Execution result, store data, destination register, function fields and control signals |
| MEM/WB            | ALU result, load data, destination register and write-back control                      |

Control signals travel alongside their data so each instruction performs the correct operation in each stage.

---

## Datapath design

### High-level datapath

```mermaid
flowchart TB
    IMEM["Instruction Memory"]
    PC["Program Counter"]
    IFID["IF/ID Register"]
    DEC["Instruction Decoder"]
    RF["Register File"]
    IMM["Immediate Generator"]
    IDEX["ID/EX Register"]

    FWD["Forwarding Unit"]
    ALU["ALU"]
    BR["Branch Unit"]
    EXMEM["EX/MEM Register"]

    DMEM["Data Memory"]
    MEMWB["MEM/WB Register"]
    MUX["Write-Back MUX"]

    HAZ["Hazard Detection Unit"]

    PC --> IMEM
    IMEM --> IFID
    IFID --> DEC

    DEC --> RF
    DEC --> IMM
    RF --> IDEX
    IMM --> IDEX

    IDEX --> FWD
    FWD --> ALU
    FWD --> BR
    ALU --> EXMEM

    EXMEM --> DMEM
    DMEM --> MEMWB
    EXMEM --> MEMWB
    MEMWB --> MUX
    MUX --> RF

    HAZ -. "Stall / Flush Control" .-> PC
    HAZ -.-> IFID
    HAZ -.-> IDEX

    BR -. "Redirect Decision" .-> PC
```

The diagram shows the major functional blocks and feedback paths. It is a conceptual view, not a pin-level schematic.

### Program counter and instruction fetch

Under normal operation:

$$PC_{next} = PC + 4$$

When a branch or jump is resolved in the EX stage, the PC is redirected to the calculated target.

The fetch unit supports:

- Sequential instruction fetching.
- PC hold during a load-use stall.
- PC redirection for taken branches.
- PC redirection for JAL and JALR.

### Register file

The register file holds 32 architectural registers, `x0` through `x31`.

| Property            | Implementation             |
| ------------------- | -------------------------- |
| Number of registers | 32                         |
| Register width      | 32 bits                    |
| Read ports          | 2 asynchronous             |
| Write ports         | 1 synchronous              |
| Reset behavior      | Initializes x0 to zero     |
| x0 protection       | Writes to x0 are blocked   |
| Write-through       | Same-cycle WB-to-ID bypass |

Register `x0` reads as zero and cannot be modified by an instruction. Registers other than `x0` are not reset; they hold unknown values in simulation until first written.

### Arithmetic Logic Unit

| Operation | Function                      |
| --------- | ----------------------------- |
| ADD       | Addition                      |
| SUB       | Subtraction                   |
| SLL       | Logical left shift            |
| SLT       | Signed less-than comparison   |
| SLTU      | Unsigned less-than comparison |
| XOR       | Bitwise XOR                   |
| SRL       | Logical right shift           |
| SRA       | Arithmetic right shift        |
| OR        | Bitwise OR                    |
| AND       | Bitwise AND                   |
| PASSB     | Pass operand B                |

Shift operations use the lower five bits of the shift operand.

### Immediate generation

| Format | Instructions                      | Immediate construction              |
| ------ | --------------------------------- | ----------------------------------- |
| R-type | Register-register operations      | No immediate                        |
| I-type | Arithmetic-immediate, loads, JALR | Sign-extended 12-bit immediate      |
| S-type | Stores                            | Reconstructed 12-bit immediate      |
| B-type | Conditional branches              | Reconstructed signed, 13-bit offset |
| U-type | LUI, AUIPC                        | Upper 20 bits shifted left by 12    |
| J-type | JAL                               | Reconstructed signed, 21-bit offset |

Branch and jump immediates keep their required least-significant zero bit.

---

## Hazard handling

Pipelining creates dependencies between instructions that are still in flight. The processor handles them with forwarding, stalling, and flushing.

### 1. Data forwarding

Forwarding supplies a result directly from a later pipeline stage to the EX-stage operand inputs, avoiding stalls.

| Forwarding path | Source                                        | Destination              |
| --------------- | --------------------------------------------- | ------------------------ |
| EX/MEM → EX     | Previous instruction's execution result       | Current EX-stage operand |
| MEM/WB → EX     | Previous instruction's final write-back value | Current EX-stage operand |

Priority, most recent first:

1. EX/MEM forwarding.
2. MEM/WB forwarding.
3. Register-file value.

Forwarding comparisons exclude `x0`. A third dependency distance (producer in WB, consumer in ID) is handled by the register file's write-through bypass.

```mermaid
flowchart LR
    MEM["EX/MEM Result"]
    WB["MEM/WB Result"]
    RF["Register File Operand"]

    MUX["Forwarding MUX"]
    ALU["EX Stage ALU"]

    MEM --> MUX
    WB --> MUX
    RF --> MUX
    MUX --> ALU
```

### 2. Load-use hazard detection

A load produces its data only after the memory-access stage, so an immediately following dependent instruction cannot use the EX/MEM forwarding path.

The hazard unit checks:

- Whether the EX-stage instruction is a load.
- Whether its destination register is nonzero.
- Whether the ID-stage instruction actually uses the matching source register.

When a load-use hazard is detected:

| Signal        | Action                                 |
| ------------- | -------------------------------------- |
| `pc_en`       | Deasserted                             |
| `if_id_en`    | Deasserted                             |
| `flush_id_ex` | Asserted                               |
| `flush_if_id` | Not asserted by the load-use condition |

The PC and IF/ID register are held while a bubble is inserted into ID/EX. After the one-cycle stall, the dependent instruction receives the loaded value through the MEM/WB forwarding path.

### 3. Control hazards

Conditional branches and jumps are resolved in the EX stage. The processor uses **predict-not-taken**: sequential fetching continues until a redirect is determined.

When a redirect occurs:

- The PC is updated to the branch or jump target.
- The instruction in IF/ID is flushed.
- The instruction entering ID/EX is flushed.
- Instructions on the wrong sequential path never commit.

A taken branch or jump therefore costs 2 bubble cycles.

| Instruction        | Target calculation       |
| ------------------ | ------------------------ |
| Conditional branch | `EX_PC + immediate`      |
| JAL                | `EX_PC + immediate`      |
| JALR               | `(RS1 + immediate) & ~1` |

For JAL and JALR, the value written to `rd` is:

$$rd = PC + 4$$

### Waveforms

**Load-use stall:** `pc_en` drops for one cycle while a bubble enters EX.

![Load-use stall](docs/waveforms/load_use_stall.png)

**Taken branch:** `ex_redirect` pulses and both wrong-path instructions are flushed.

![Branch flush](docs/waveforms/branch_flush.png)

---

## Instruction support

| Instruction group    | Supported operations           |
| -------------------- | ------------------------------ |
| R-type arithmetic    | ADD, SUB                       |
| R-type shifts        | SLL, SRL, SRA                  |
| R-type comparisons   | SLT, SLTU                      |
| R-type logical       | XOR, OR, AND                   |
| I-type arithmetic    | ADDI                           |
| I-type shifts        | SLLI, SRLI, SRAI               |
| I-type comparisons   | SLTI, SLTIU                    |
| I-type logical       | XORI, ORI, ANDI                |
| Loads                | LB, LH, LW, LBU, LHU           |
| Stores               | SB, SH, SW                     |
| Conditional branches | BEQ, BNE, BLT, BGE, BLTU, BGEU |
| Unconditional jumps  | JAL, JALR                      |
| Upper-immediate      | LUI, AUIPC                     |

The control unit validates supported function-field encodings for the implemented groups. Unsupported encodings produce inactive control signals and behave as bubbles.

**Scope:** This implements the principal RV32I integer datapath and the instruction groups above. It does not claim complete compliance with the RISC-V Unprivileged ISA specification (`FENCE`, `ECALL` and `EBREAK` are not implemented).

---

## Memory subsystem

The processor uses a Harvard organization with separate instruction and data memories.

### Instruction memory

| Property                | Implementation                 |
| ----------------------- | ------------------------------ |
| Width                   | 32 bits                        |
| Default depth           | 1024 words                     |
| Read behavior           | Asynchronous                   |
| Organization            | Word-addressed                 |
| Initialization          | NOP-filled by default          |
| External initialization | Optional `$readmemh` parameter |
| Write interface         | None                           |

The instruction memory returns a NOP for non-word-aligned fetch addresses. The core instantiates it with default parameters, and the integration testbench loads instructions directly into the memory array through a hierarchical reference.

### Data memory

| Property         | Implementation                       |
| ---------------- | ------------------------------------ |
| Width            | 32 bits                              |
| Default depth    | 1024 words                           |
| Read behavior    | Asynchronous                         |
| Write behavior   | Synchronous                          |
| Organization     | Byte-addressable within 32-bit words |
| Initial contents | Zero                                 |

| Load | Description            | Result extension |
| ---- | ---------------------- | ---------------- |
| LB   | Load byte              | Sign-extended    |
| LH   | Load halfword          | Sign-extended    |
| LW   | Load word              | Full 32-bit word |
| LBU  | Load byte unsigned     | Zero-extended    |
| LHU  | Load halfword unsigned | Zero-extended    |

| Store | Description     |
| ----- | --------------- |
| SB    | Store byte      |
| SH    | Store halfword  |
| SW    | Store full word |

Byte and halfword stores update only the selected part of the memory word and preserve the other bytes.

**Alignment:** Misaligned halfword and word accesses are not supported, and no misalignment exceptions are generated.

---

## Repository structure

```text
rv32i-pipelined-core/
├── rtl/
│   ├── rv32i_pkg.sv
│   ├── regfile.sv
│   ├── alu.sv
│   ├── imm_decode.sv
│   ├── control_unit.sv
│   ├── branch_unit.sv
│   ├── fetch.sv
│   ├── decode.sv
│   ├── pipeline_regs.sv
│   ├── hazard_unit.sv
│   ├── rv32i_core.sv
│   ├── imem.sv
│   └── dmem.sv
├── tb/
│   ├── tb_regfile.sv
│   ├── tb_alu.sv
│   ├── tb_imm_decode.sv
│   ├── tb_dmem.sv
│   └── tb_rv32i_core.sv
├── docs/
│   ├── design_notes.md
│   └── waveforms/
├── build/                  # Local Vivado build directory (git-ignored)
└── README.md
```

### Module breakdown

| Module             | Responsibility                                                                                       |
| ------------------ | ---------------------------------------------------------------------------------------------------- |
| `rv32i_pkg.sv`     | Shared opcode constants, ALU operations, forwarding selections, control structure and NOP definition |
| `fetch.sv`         | Program-counter update, stall hold and redirect handling                                             |
| `decode.sv`        | Instruction field extraction, register-file interface and control integration                        |
| `regfile.sv`       | 32 × 32-bit register bank with asynchronous reads, synchronous writes and write-through bypass       |
| `imm_decode.sv`    | I, S, B, U and J immediate reconstruction                                                            |
| `control_unit.sv`  | Instruction validation and control-signal generation                                                 |
| `alu.sv`           | Arithmetic, logical, shift and comparison operations                                                 |
| `branch_unit.sv`   | Conditional branch evaluation                                                                        |
| `pipeline_regs.sv` | IF/ID, ID/EX, EX/MEM and MEM/WB pipeline registers                                                   |
| `hazard_unit.sv`   | Forwarding selection, load-use detection, stalls and flush control                                   |
| `imem.sv`          | Instruction storage and fetch interface                                                              |
| `dmem.sv`          | Load/store data memory                                                                               |
| `rv32i_core.sv`    | Top-level integration of the datapath and control logic                                              |

---

## Verification and testing

Verification uses SystemVerilog testbenches in the Vivado Simulator (XSim): module-level tests plus an integration test that runs an instruction sequence through the full pipeline.

### Testbench coverage

| Testbench          | Verification focus                                                                                 |
| ------------------ | -------------------------------------------------------------------------------------------------- |
| `tb_regfile.sv`    | Register writes, asynchronous reads, x0 protection and write-through bypass                        |
| `tb_alu.sv`        | Arithmetic, shifts, comparisons, logical operations and zero flag                                  |
| `tb_imm_decode.sv` | Immediate reconstruction and sign extension across instruction formats                             |
| `tb_dmem.sv`       | Loads, stores, byte offsets, signed/unsigned extension and byte preservation                       |
| `tb_rv32i_core.sv` | Integrated instruction execution, register results, memory operations, hazards, branches and jumps |

### Recorded simulation results

| Testbench         |              Checks | Errors | Result |
| ----------------- | ------------------: | -----: | ------ |
| Data memory       |                  20 |      0 | PASS   |
| Core integration  |                  26 |      0 | PASS   |
| Register file     | Module-level checks |      0 | PASS   |
| ALU               |  Testbench included |      — | Not yet recorded |
| Immediate decoder |  Testbench included |      — | Not yet recorded |

### Integration test program

The core integration test loads a 29-instruction program directly into instruction memory. It exercises:

- Immediate and register-register arithmetic.
- Store and load operations.
- Load-use dependency handling (stall plus MEM/WB forwarding).
- EX/MEM and MEM/WB forwarding, including store data and jump targets.
- Taken and not-taken conditional branches, with branch flushing.
- JAL and JALR redirection and link-register values.
- LUI and AUIPC.
- Signed and unsigned comparisons.
- Logical and arithmetic right shifts.
- Signed and unsigned byte loads.

The testbench checks final register and memory contents. It also confirms that instructions on flushed wrong paths never write the register file: those destination registers stay at their uninitialized value (`X`) rather than being written.

```text
Instructions loaded : 29
Checks completed    : 26
Errors              : 0
tb_rv32i_core: PASS
```

```text
Checks completed : 20
Errors           : 0
PASS: all data-memory tests passed
```

### What this does and does not show

These results show that the recorded test cases passed. They do not establish exhaustive ISA compliance or formal verification. The integration test is a single directed program with hand-computed expected values.

Not yet done:

- Randomized or multi-program regression against an independent golden model (a Python RV32I reference simulator is planned).
- Functional coverage across instruction types.
- Mutation testing of the hazard logic to measure how well the testbench detects deliberate bugs.

---

## Tools and technologies

| Tool / Technology        | Usage                                        |
| ------------------------ | -------------------------------------------- |
| SystemVerilog            | RTL implementation and testbench development |
| AMD Xilinx Vivado 2025.2 | RTL project management and simulation        |
| XSim                     | Behavioral simulation                        |
| Git / GitHub             | Version control and hosting                  |

---

## Running the project

### Prerequisites

- AMD Xilinx Vivado 2025.2 or a compatible version supporting the SystemVerilog constructs used here.
- Vivado Simulator (XSim).
- Git (optional, for cloning).

### Clone and open in Vivado

```bash
git clone https://github.com/ojas-v/rv32i-pipelined-core.git
cd rv32i-pipelined-core
```

1. Launch Vivado and create an RTL project (keep it under `build/`, which is git-ignored).
2. Add the files from `rtl/` as Design Sources.
3. Add the files from `tb/` as Simulation Sources.
4. Set the desired testbench as the simulation top.
5. Run **Run Simulation → Run Behavioral Simulation**.
6. Check the Tcl console for `PASS`, and use the waveform viewer to inspect signals.

### Compilation order

`rtl/rv32i_pkg.sv` must be compiled before any module that imports it. Vivado usually resolves this automatically; if it reports unknown types such as `ctrl_t`, move the package to the top of Compile Order.

### Simulation tops

| Test              | Simulation top  |
| ----------------- | --------------- |
| Register file     | `tb_regfile`    |
| ALU               | `tb_alu`        |
| Immediate decoder | `tb_imm_decode` |
| Data memory       | `tb_dmem`       |
| Full processor    | `tb_rv32i_core` |

The core testbench builds its own program with encoder functions and loads it through the DUT hierarchy, so no assembler or external program image is needed.

---

## Design scope and limitations

The project focuses on the integer datapath, pipelining, and hazard handling rather than a complete processor subsystem.

| Feature                                       | Status          |
| --------------------------------------------- | --------------- |
| Five-stage pipeline                           | Implemented     |
| RV32I integer instruction groups listed above | Implemented     |
| EX/MEM and MEM/WB forwarding                  | Implemented     |
| Register-file write-through bypass            | Implemented     |
| Load-use stall                                | Implemented     |
| Branch and jump flushing                      | Implemented     |
| Harvard instruction/data memories             | Implemented     |
| Byte, halfword and word memory operations     | Implemented     |
| FENCE, ECALL, EBREAK                          | Not implemented |
| Misaligned-access exceptions                  | Not implemented |
| Machine-mode CSRs and privilege architecture  | Not implemented |
| Exceptions and interrupts                     | Not implemented |
| Compressed instructions (RVC)                 | Not implemented |
| Multiplication/division extension (M)         | Not implemented |
| Cache hierarchy                               | Not implemented |
| AXI or external memory bus interface          | Not implemented |
| Dynamic branch prediction                     | Not implemented |
| Formal verification                           | Not performed   |
| Synthesis / timing closure                    | Not performed   |

This is an educational RTL implementation and a base for further computer-architecture exploration.

---

## Planned work

- Python RV32I instruction-set simulator as a golden reference, with a regression runner.
- Functional coverage across R, I, S, B, U and J instruction types.
- Mutation testing of the forwarding, stall and flush logic.
- Synthesis and timing results on an FPGA target.
- Optional: branch predictor to reduce the 2-cycle taken-branch penalty.

---

## Repository

**GitHub:** [github.com/ojas-v/rv32i-pipelined-core](https://github.com/ojas-v/rv32i-pipelined-core)

---

<p align="center">
  <strong>Designed and implemented by Ojas Vaidya</strong><br/>
  <sub>Electronics and Communication Engineering · IIITDM Kancheepuram</sub>
</p>
