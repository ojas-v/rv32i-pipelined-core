# RV32I Five-Stage Pipelined Processor

A synthesizable, modular RISC-V processor core implemented in **SystemVerilog**, featuring a classic five-stage pipeline, data forwarding, load-use hazard detection, control-hazard handling, and separate instruction and data memories.

\<p align="center">   \<strong>Computer Architecture · RTL Design · Digital Systems · Processor Verification\</strong> \</p>

---

## Overview

This project implements a 32-bit RISC-V processor based on the RV32I base integer instruction architecture.

The processor uses a classic five-stage pipeline:

1. **IF — Instruction Fetch**
2. **ID — Instruction Decode and Register Read**
3. **EX — Execute and Branch Resolution**
4. **MEM — Data Memory Access**
5. **WB — Register Write-Back**

The design goes beyond a basic pipelined datapath by incorporating mechanisms required to maintain correct instruction execution in the presence of data and control dependencies.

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
- Modular testbenches and integration-level verification.
- Debug outputs for observing program-counter and write-back activity.

---

## Architecture

### Five-stage pipeline

The processor divides instruction execution into five stages. Pipeline registers preserve intermediate data and control signals between consecutive stages.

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

The pipeline uses four inter-stage register groups:

| Pipeline register | Information transferred                                                                 |
| ----------------- | --------------------------------------------------------------------------------------- |
| IF/ID             | Instruction and program counter                                                         |
| ID/EX             | PC, source operands, immediate, register addresses, function fields and control signals |
| EX/MEM            | Execution result, store data, destination register, function fields and control signals |
| MEM/WB            | ALU result, load data, destination register and write-back control                      |

Control signals travel alongside their corresponding data to ensure that each instruction performs the correct operation in the appropriate stage.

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

The diagram represents the major functional blocks and feedback paths. It is a conceptual datapath view rather than a pin-level schematic.

### Program counter and instruction fetch

The fetch unit maintains the current 32-bit PC.

Under normal operation:

[
PC\_{next}=PC+4
]

When a branch or jump is resolved in the EX stage, the processor redirects the PC to the calculated target.

The fetch unit supports:

- Sequential instruction fetching.
- PC hold during a load-use stall.
- PC redirection for taken branches.
- PC redirection for JAL and JALR.

### Register file

The register file contains 32 architectural registers:

[
x_0,x_1,\ldots,x\_{31}
]

| Property            | Implementation             |
| ------------------- | -------------------------- |
| Number of registers | 32                         |
| Register width      | 32 bits                    |
| Read ports          | 2 asynchronous             |
| Write ports         | 1 synchronous              |
| Reset behavior      | Initializes x0 to zero     |
| x0 protection       | Writes to x0 are blocked   |
| Write-through       | Same-cycle WB-to-ID bypass |

The register file supports two simultaneous source reads and one destination write.

Register x0 always reads as zero and cannot be modified by an instruction.

### Arithmetic Logic Unit

The ALU supports the following operations:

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

Shift operations use the lower five bits of the shift operand, as required for 32-bit integer operations.

### Immediate generation

The immediate decoder reconstructs and sign-extends the immediate field according to the instruction format.

| Format | Instructions                      | Immediate construction              |
| ------ | --------------------------------- | ----------------------------------- |
| R-type | Register-register operations      | No immediate                        |
| I-type | Arithmetic-immediate, loads, JALR | Sign-extended 12-bit immediate      |
| S-type | Stores                            | Reconstructed 12-bit immediate      |
| B-type | Conditional branches              | Reconstructed signed, 13-bit offset |
| U-type | LUI, AUIPC                        | Upper 20 bits shifted left by 12    |
| J-type | JAL                               | Reconstructed signed, 21-bit offset |

Branch and jump immediates preserve their required least-significant zero bit.

---

## Hazard handling

Pipelining introduces dependencies between instructions that may still be executing in earlier stages. The processor implements forwarding, stalling, and flushing to handle these situations.

### 1. Data forwarding

Forwarding reduces unnecessary pipeline stalls by supplying a result directly from a later pipeline stage to the EX-stage operand inputs.

Two forwarding paths are implemented:

| Forwarding path | Source                                        | Destination              |
| --------------- | --------------------------------------------- | ------------------------ |
| EX/MEM → EX     | Previous instruction's execution result       | Current EX-stage operand |
| MEM/WB → EX     | Previous instruction's final write-back value | Current EX-stage operand |

The forwarding unit prioritizes the most recent available result:

1. EX/MEM forwarding.
2. MEM/WB forwarding.
3. Register-file value.

Forwarding comparisons exclude x0.

### Forwarding concept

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

A load instruction produces its data after the memory-access stage. An immediately following instruction that depends on that result cannot safely use the normal EX/MEM forwarding path.

The hazard unit detects this dependency by checking:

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

This holds the PC and IF/ID register while inserting a bubble into the ID/EX stage.

The dependent instruction can then receive the loaded value through the later write-back forwarding path.

### 3. Control hazards

Conditional branches and jumps are resolved in the EX stage.

The processor follows a **predict-not-taken** approach: sequential fetching continues until a redirect is determined.

When a redirect occurs:

- The PC is updated to the branch or jump target.
- The instruction in IF/ID is flushed.
- The instruction entering ID/EX is flushed.
- Instructions on the incorrect sequential path are prevented from executing.

### Branch and jump handling

| Instruction        | Target calculation       |
| ------------------ | ------------------------ |
| Conditional branch | `EX_PC + immediate`      |
| JAL                | `EX_PC + immediate`      |
| JALR               | `(RS1 + immediate) & ~1` |

For JAL and JALR, the return address is calculated as:

[
rd=PC+4
]

---

## Instruction support

The implementation covers the following RV32I instruction groups.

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

The control unit validates supported function-field encodings for the implemented instruction groups. Unsupported encodings produce inactive control signals and therefore behave as bubbles in the pipeline.

**Scope:** This is an implementation of the principal RV32I integer datapath and instruction groups listed above, not a claim of complete compliance with every instruction and architectural requirement in the RISC-V Unprivileged ISA specification.

---

## Memory subsystem

The processor follows a Harvard memory organization, with separate instruction and data memories.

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

The instruction memory returns a NOP for non-word-aligned fetch addresses.

The core currently instantiates the instruction memory using its default parameters. The integration testbench loads instructions directly into the memory array through a hierarchical reference.

### Data memory

| Property         | Implementation                       |
| ---------------- | ------------------------------------ |
| Width            | 32 bits                              |
| Default depth    | 1024 words                           |
| Read behavior    | Asynchronous                         |
| Write behavior   | Synchronous                          |
| Organization     | Byte-addressable within 32-bit words |
| Initial contents | Zero                                 |

### Load operations

| Instruction | Description            | Result extension |
| ----------- | ---------------------- | ---------------- |
| LB          | Load byte              | Sign-extended    |
| LH          | Load halfword          | Sign-extended    |
| LW          | Load word              | Full 32-bit word |
| LBU         | Load byte unsigned     | Zero-extended    |
| LHU         | Load halfword unsigned | Zero-extended    |

### Store operations

| Instruction | Description     |
| ----------- | --------------- |
| SB          | Store byte      |
| SH          | Store halfword  |
| SW          | Store full word |

Byte and halfword stores update only the selected portion of the corresponding memory word, preserving the remaining bytes.

**Memory alignment:** Misaligned halfword and word accesses are not supported. The implementation does not provide architectural misalignment exceptions.

---

## RTL repository structure

```text
rv32i-pipelined-core/
│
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
│
├── tb/
│   ├── tb_regfile.sv
│   ├── tb_alu.sv
│   ├── tb_imm_decode.sv
│   ├── tb_dmem.sv
│   └── tb_rv32i_core.sv
│
├── docs/
│   ├── design_notes.md
│   └── waveforms/
│       └── tb_rv32i_core_behav.wcfg
│
├── build/                  # Local Vivado build directory (ignored)
│
└── README.md
```

### Module breakdown

| Module             | Responsibility                                                                                       |
| ------------------ | ---------------------------------------------------------------------------------------------------- |
| `rv32i_pkg.sv`     | Shared opcode constants, ALU operations, forwarding selections, control structure and NOP definition |
| `fetch.sv`         | Program-counter update, stall hold and redirect handling                                             |
| `decode.sv`        | Instruction field extraction, register-file interface and control integration                        |
| `regfile.sv`       | 32 × 32-bit register bank with asynchronous reads and synchronous writes                             |
| `imm_decode.sv`    | I, S, B, U and J immediate reconstruction                                                            |
| `control_unit.sv`  | Instruction validation and control-signal generation                                                 |
| `alu.sv`           | Arithmetic, logical, shift and comparison operations                                                 |
| `branch_unit.sv`   | Conditional branch evaluation                                                                        |
| `pipeline_regs.sv` | IF/ID, ID/EX, EX/MEM and MEM/WB pipeline registers                                                   |
| `hazard_unit.sv`   | Forwarding selection, load-use detection, stalls and flush control                                   |
| `imem.sv`          | Instruction storage and fetch interface                                                              |
| `dmem.sv`          | Load/store data memory                                                                               |
| `rv32i_core.sv`    | Top-level integration of the processor datapath and control logic                                    |

---

## Verification and testing

Verification is performed using SystemVerilog testbenches in Vivado Simulator (XSim).

The project includes both module-level tests and an integration-level test that executes an instruction sequence through the complete processor pipeline.

### Testbench coverage

| Testbench          | Verification focus                                                                                 |
| ------------------ | -------------------------------------------------------------------------------------------------- |
| `tb_regfile.sv`    | Register writes, asynchronous reads, x0 protection and write-through bypass                        |
| `tb_alu.sv`        | Arithmetic, shifts, comparisons, logical operations and zero flag                                  |
| `tb_imm_decode.sv` | Immediate reconstruction and sign extension across instruction formats                             |
| `tb_dmem.sv`       | Loads, stores, byte offsets, signed/unsigned extension and byte preservation                       |
| `tb_rv32i_core.sv` | Integrated instruction execution, register results, memory operations, hazards, branches and jumps |

### Recorded simulation results

| Testbench         |              Checks |            Errors | Recorded result |
| ----------------- | ------------------: | ----------------: | --------------- |
| Data memory       |                  20 |                 0 | PASS            |
| Core integration  |                  26 |                 0 | PASS            |
| Register file     | Module-level checks |                 0 | PASS            |
| ALU               |  Testbench included | Not recorded here | Not claimed     |
| Immediate decoder |  Testbench included | Not recorded here | Not claimed     |

### Integration test program

The core integration test loads a 29-instruction program directly into instruction memory.

The program exercises:

- Immediate arithmetic.
- Register-register arithmetic.
- Store and load operations.
- Load-use dependency handling.
- Taken and not-taken conditional branches.
- Branch flushing.
- JAL and JALR redirection.
- Jump link-register values.
- LUI and AUIPC.
- Signed and unsigned comparisons.
- Logical and arithmetic right shifts.
- Signed and unsigned byte loads.
- Register x0 protection.

The testbench checks final register and memory contents after execution.

Recorded XSim output:

```text
Instructions loaded : 29
Checks completed     : 26
Errors               : 0
tb_rv32i_core: PASS
```

Data-memory verification:

```text
Checks completed : 20
Errors           : 0
PASS: all data-memory tests passed
```

These results establish that the recorded test cases passed. They do not establish exhaustive ISA compliance or formal verification.

---

## Tools and technologies

| Tool / Technology        | Usage                                        |
| ------------------------ | -------------------------------------------- |
| SystemVerilog            | RTL implementation and testbench development |
| AMD Xilinx Vivado 2025.2 | RTL project management and simulation        |
| XSim                     | Behavioral simulation                        |
| Git                      | Version control                              |
| GitHub                   | Source-code hosting and project tracking     |

---

## Running the project

### Prerequisites

- AMD Xilinx Vivado 2025.2 or a compatible version supporting the SystemVerilog constructs used in the design.
- Vivado Simulator (XSim).
- Git (optional, for cloning the repository).

### Clone the repository

```bash
git clone https://github.com/ojas-v/rv32i-pipelined-core.git
cd rv32i-pipelined-core
```

### Open in Vivado

1. Launch Vivado.
2. Create or open a Vivado RTL project.
3. Add the source files from `rtl/`.
4. Add the testbench files from `tb/` under Simulation Sources.
5. Set the desired testbench as the simulation top.
6. Run **Run Simulation → Run Behavioral Simulation**.
7. Inspect the simulation console and waveform viewer.

### Compilation order

The package must be compiled before modules that import it.

A suitable source-analysis order is:

1. `rtl/rv32i_pkg.sv`
2. `rtl/regfile.sv`
3. `rtl/alu.sv`
4. `rtl/imm_decode.sv`
5. `rtl/branch_unit.sv`
6. `rtl/control_unit.sv`
7. `rtl/fetch.sv`
8. `rtl/decode.sv`
9. `rtl/pipeline_regs.sv`
10. `rtl/hazard_unit.sv`
11. `rtl/imem.sv`
12. `rtl/dmem.sv`
13. `rtl/rv32i_core.sv`
14. Selected testbench

Vivado may manage compilation order automatically when dependencies are correctly recognized.

### Running individual tests

Select the corresponding testbench as the simulation top:

| Test              | Simulation top  |
| ----------------- | --------------- |
| Register file     | `tb_regfile`    |
| ALU               | `tb_alu`        |
| Immediate decoder | `tb_imm_decode` |
| Data memory       | `tb_dmem`       |
| Full processor    | `tb_rv32i_core` |

For the core integration test, the testbench initializes the instruction memory through the DUT hierarchy. It does not require a separate assembler or external program image.

---

## Design scope and limitations

The project intentionally focuses on the core integer datapath, pipelining, and hazard handling rather than implementing a complete commercial processor subsystem.

| Feature                                       | Status          |
| --------------------------------------------- | --------------- |
| Five-stage pipeline                           | Implemented     |
| RV32I integer instruction groups listed above | Implemented     |
| EX/MEM forwarding                             | Implemented     |
| MEM/WB forwarding                             | Implemented     |
| Load-use stall                                | Implemented     |
| Branch and jump flushing                      | Implemented     |
| Harvard instruction/data memories             | Implemented     |
| Byte, halfword and word memory operations     | Implemented     |
| Misaligned-access exceptions                  | Not implemented |
| Machine-mode CSRs and privilege architecture  | Not implemented |
| Exceptions and interrupts                     | Not implemented |
| Compressed instructions (RVC)                 | Not implemented |
| Multiplication/division extension (M)         | Not implemented |
| Cache hierarchy                               | Not implemented |
| AXI or external memory bus interface          | Not implemented |
| Dynamic branch prediction                     | Not implemented |
| Formal verification                           | Not performed   |

The design is intended as an educational RTL implementation and a foundation for further computer architecture and processor-design exploration.

---

## Engineering concepts demonstrated

This project provided practical experience with:

- RTL design using synthesizable SystemVerilog.
- Datapath and control-path design.
- Instruction decoding and immediate generation.
- Register-file architecture.
- Arithmetic and logical execution units.
- Pipeline partitioning and inter-stage state.
- Data hazards and forwarding networks.
- Pipeline stalls, bubbles and flushes.
- Control-flow redirection.
- Memory byte-enable logic and sign extension.
- Modular testbench development.
- Behavioral simulation and waveform debugging.
- Git-based version control and project organization.

---

## Repository

**GitHub:** [https://github.com/ojas-v/rv32i-pipelined-core](https://github.com/ojas-v/rv32i-pipelined-core)

**Latest recorded commit:** `48cd7e2`

**Branch:** `main`

---

\<p align="center">
&#x20; \<strong>Designed and implemented by Ojas Vaidya\</strong>
&#x20; \<br/>
&#x20; \<sub>Electronics and Communication Engineering · IIITDM Kancheepuram\</sub>
&#x20; \<br/>\<br/>
&#x20; \<em>From instruction encoding to a functioning pipelined datapath.\</em>
\</p>
