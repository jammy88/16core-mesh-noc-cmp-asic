# 16-Core Network-on-Chip Multiprocessor: RTL to Layout

A 16-core chip multiprocessor (CMP) built from scratch in Verilog and taken through the full ASIC flow in a 45 nm technology: synthesis, static timing analysis, logic equivalence checking, place and route, clock tree synthesis and DRC. Each core is a 4-stage pipelined 64-bit SIMD processor, and the 16 cores talk to each other through a 4x4 mesh network-on-chip.

Course project for EE577B (VLSI System Design) at USC, Fall 2026, by Tsung-Yu Wang.

<p align="center">
  <img src="docs/images/layout_final_routed.png" width="440" alt="Final routed layout of the 16-core CMP">
  <br>
  <em>Final routed layout (Innovus), 3.85 mm<sup>2</sup> die, 805,081 instances.</em>
</p>

## Results at a glance

| | Synthesis (Design Compiler) | Place and route (Innovus) |
|---|---|---|
| Clock | 4 ns (250 MHz), setup slack +0.050 ns | 16 ns, setup slack +1.716 ns post-route |
| Area | 2.49 mm<sup>2</sup> cell area | 3.85 mm<sup>2</sup> die, 59.3% density |
| Power | 347.0 mW | 389.9 mW (vectorless, activity 0.2) |
| Clock tree | | 91,088 sinks, skew 84 ps |
| Checks | LEC: 87,840 points equivalent, 0 non-equivalent | 0 timing violations, 0 DRC violations, no opens or shorts |

Highlights:

- **-63% ALU area** with one shared multi-width datapath instead of one unit per SIMD width.
- **-80% ALU dynamic power** (3.04 mW to 0.60 mW, synthesis estimate) with operand isolation, for +0.8% area.
- **-59.8% chip area** (6.19 mm<sup>2</sup> to 2.49 mm<sup>2</sup>) by switching the special function unit from pipelined to sequential DesignWare cells.

## Architecture

<p align="center">
  <img src="docs/images/fig_cmp.png" width="640" alt="4x4 mesh and one node">
</p>

Each of the 16 nodes has a Cardinal processor, a network interface (NIC) and a 5-port router. A processor sends a 64-bit packet by storing to its NIC and receives one by loading from it.

### Processor (`cardinal_cpu`)

<p align="center">
  <img src="docs/images/fig_cpu.png" width="640" alt="Processor pipeline">
</p>

- 4-stage pipeline (IF, ID, EX/MEM, WB), 32-bit instructions, 32 x 64-bit register file.
- SIMD on 8, 16, 32 or 64-bit subfields: logic, add, subtract, shifts, RTTH, multiply, square, divide, modulo, square root, loads, stores and branches.
- Full forwarding (WB to EX and WB to ID). Branches resolve in ID; a branch on a register still being computed in EX waits one cycle.
- `alu`: combinational shared datapath. Add and subtract use one 64-bit adder with carry blocking at the subfield boundaries; shifts use one 6-stage barrel shifter. Operand isolation keeps unused units from switching.
- `sfu`: multiply, divide, square and square root on sequential DesignWare cells (`DW_mult_seq`, `DW_div_seq`, `DW_sqrt_seq`). The pipeline holds EX until the result is ready (8 cycles, 10 for divide and modulo).

### Network interface (`cardinal_nic`)

Memory mapped: a load or store with address bits [16:17] = 11 goes to one of four NIC registers (input buffer, input status, output buffer, output status). Timing matches the data memory. A packet leaves the output buffer only when the router is ready and the router polarity matches the packet's virtual channel.

### Router and mesh (`gold_router`, `gold_mesh_4x4`)

- 5 ports (N2S, S2N, E2W, W2E, PE), two virtual channels per port with one buffer each, and a polarity signal that alternates the two VCs every cycle.
- XY dimension-order routing from separate x and y hop counts in the packet (deadlock free on a mesh).
- Round-robin arbiter per output port and VC.
- Packet format: VC, destination x/y, unary hop counts, source node, 32-bit payload.

## Verification

| Level | What was checked |
|---|---|
| RTL simulation | Course CMP test: every node sends three packets and receives three; all 2048 data-memory locations match the expected dumps |
| Unit tests | `tb/unit`: SFU against a golden model (directed edge cases and random operands for every function and width), and CPU stall behaviour around SFU instructions cycle by cycle |
| System tests | `tests/`: three 16-node programs (SFU with NIC traffic, forwarding and hazards around SFU operations, program ending right after an SFU instruction). Expected dumps come from an independent Python ISA reference model (`tests/cardinal_tool.py`) |
| Post-synthesis simulation | Same tests on the netlist with SDF back-annotation (100% of path delays and timing checks annotated); all pass |
| Logic equivalence | Conformal LEC, RTL vs netlist: 87,840 compare points, all equivalent. A netlist with one inverter inserted on a primary output is flagged at exactly that point |
| Physical | Timing before CTS, after CTS and after routing, `verify_drc` and `verifyConnectivity` clean |

## Physical design

Flow: Design Compiler (4 ns) -> PrimeTime STA -> Conformal LEC -> Innovus (floorplan at 0.60 utilization, power planning, placement, CCOpt clock tree, hold fixing, routing, DRC repair) on FreePDK45 / gscl45nm.

| Stage | Setup WNS |
|---|---|
| Pre-CTS | +3.305 ns |
| Post-CTS | +1.637 ns |
| Post-route | +1.716 ns |

Post-CTS hold slack is +0.050 ns after fixing. The critical path at every stage is the 64-bit divider (`DW_div_seq`). Synthesis meets 4 ns because it sees no wire delay; after routing this path is 14.4 ns, so place and route closes at 16 ns.

Where the area goes (synthesis, share of the chip): SFU 48.7%, register file 23.5%, routers 17.2%, ALU/decoder/pipeline registers 9.0%, NIC 1.6%. Clock gating, a shared multi-width SFU and physical-aware synthesis are the next steps.

## Repository layout

```
rtl/       Verilog source (processor, NIC, router, mesh, top level)
tb/unit/   Unit testbenches for the SFU and the CPU stall logic
tests/     Python assembler + ISA reference model, 16-node test programs
results/   Synthesis, STA, LEC and place-and-route reports
docs/      Figures
```

The memory models, the top-level testbench, the makefile and the EDA scripts are course material and are not included, so this repository is for reading rather than for re-running the flow. The synthesis and place-and-route runs need Synopsys, Cadence and DesignWare tools.

## Tools

Verilog-2001, Cadence NC-Sim, Synopsys Design Compiler and PrimeTime (DesignWare), Cadence Conformal LEC and Innovus, Python 3.
