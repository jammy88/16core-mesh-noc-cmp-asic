////////////////////////////////////////////////////////////////////////////
// Cardinal processor (EE577B Phase 3): Phase 2 processor plus the NIC interface
//
// Module name and ports are fixed: the Phase 2 ports and five NIC ports.
//
// NIC address decoding (addr_out = {16'b0, immediate}):
//   * addr_out[16:17] = 11: NIC access. addr_out[30:31] selects the NIC
//     register (addr_nic). nicEn is set (nicWrEn for a store); memEn and
//     memWrEn stay 0.
//   * Otherwise: data memory access as in Phase 2; nicEn stays 0.
//
// NIC timing is the same as the data memory: the inputs are sampled at a
// rising edge and the load data appears on dout_nic in the next cycle (WB),
// where a data memory load uses d_in.
////////////////////////////////////////////////////////////////////////////
// 4-stage pipeline: IF, ID, EX/MEM, WB.
// Naming: pipeline registers are <from>_<to>_<field> (if_id_inst, id_ex_opA, ex_wb_result);
// signals inside one stage are <stage>_<field> (id_srcA, ex_opA, wb_data).
module cardinal_cpu (
    input         clk,        // rising-edge clock
    input         reset,      // synchronous, active high
    input  [0:31] inst_in,    // instruction from the instruction memory
    input  [0:63] d_in,       // load data from the data memory
    output [0:31] pc_out,     // instruction memory address (byte address)
    output [0:31] addr_out,   // data memory address (64-bit word address)
    output        memEn,      // data memory enable (load or store)
    output        memWrEn,    // data memory write enable (store)
    output [0:63] d_out,      // store data to the data memory
    output [0:1]  addr_nic,   // NIC register address (addr_out[30:31])
    output [0:63] din_nic,    // store data to the NIC (NIC port d_in)
    input  [0:63] dout_nic,   // load data from the NIC (NIC port d_out)
    output        nicEn,      // NIC enable (load or store to a NIC address)
    output        nicWrEn     // NIC write enable (store to a NIC address)
);

    // ---------------------------------------------------------------------
    // State: PC and the three pipeline registers
    // All of them are cleared by reset; all zeros is a NOP (bubble).
    // ---------------------------------------------------------------------
    reg [0:31] pc;                  // IF: address of the instruction being fetched

    reg [0:31] if_id_inst;          // IF/ID: instruction

    reg        id_ex_regWrEn;       // ID/EX: writes the register file
    reg        id_ex_isLoad;        // ID/EX: write-back data is load data (d_in or dout_nic)
    reg [0:7]  id_ex_byteEn;        // ID/EX: bytes of rD to write
    reg        id_ex_memEn;         // ID/EX: data memory access
    reg        id_ex_memWrEn;       // ID/EX: data memory write
    reg        id_ex_nicEn;         // ID/EX: NIC access (load or store)
    reg        id_ex_nicWrEn;       // ID/EX: NIC write (store)
    reg [0:5]  id_ex_func;          // ID/EX: ALU/SFU operation
    reg [0:1]  id_ex_ww;            // ID/EX: operand width
    reg [0:4]  id_ex_srcA;          // ID/EX: register number of operand A (compared with ex_wb_rd in EX)
    reg [0:4]  id_ex_srcB;          // ID/EX: register number of operand B (rD for VSD)
    reg [0:4]  id_ex_rd;            // ID/EX: destination register number
    reg [0:63] id_ex_opA;           // ID/EX: operand A value read in ID (may be stale, fixed by EX forwarding)
    reg [0:63] id_ex_opB;           // ID/EX: operand B value read in ID (may be stale, fixed by EX forwarding)
    reg [0:15] id_ex_imm;           // ID/EX: immediate (data memory address of VLD and VSD)

    reg        ex_wb_regWrEn;       // EX/WB: writes the register file
    reg        ex_wb_isLoad;        // EX/WB: write-back data is load data (d_in or dout_nic)
    reg        ex_wb_isNic;         // EX/WB: load data comes from dout_nic (NIC load)
    reg [0:7]  ex_wb_byteEn;        // EX/WB: bytes of rD to write
    reg [0:4]  ex_wb_rd;            // EX/WB: destination register number
    reg [0:63] ex_wb_result;        // EX/WB: ALU/SFU result

    reg [0:3]  ex_sfu_cnt;          // EX: cycles the SFU instruction in EX has already waited

    // ---------------------------------------------------------------------
    // WB stage: write-back data and the byte mask used by both forwarding paths
    // The register file is written at the END of the WB cycle, so during the WB cycle
    // the new value is only on wb_data. ID and EX take it from there (forwarding).
    // ---------------------------------------------------------------------
    wire [0:63] wb_data;            // data written to the register file this cycle
    wire [0:63] wb_mask;            // 1 on every bit of a byte that WB writes

    // VLD data arrives in the WB cycle, on dout_nic for a NIC load and on d_in otherwise;
    // every other instruction uses the EX result
    assign wb_data = ex_wb_isLoad ? (ex_wb_isNic ? dout_nic : d_in) : ex_wb_result;

    // Example: byteEn = 8'b10100000 gives mask = FF00FF0000000000 ({8{x}} repeats x 8 times)
    assign wb_mask = {{8{ex_wb_byteEn[0]}}, {8{ex_wb_byteEn[1]}}, {8{ex_wb_byteEn[2]}}, {8{ex_wb_byteEn[3]}},
                      {8{ex_wb_byteEn[4]}}, {8{ex_wb_byteEn[5]}}, {8{ex_wb_byteEn[6]}}, {8{ex_wb_byteEn[7]}}};

    // ---------------------------------------------------------------------
    // EX stall: an SFU instruction stays in EX until its sequential unit has the result
    // The units start in the first EX cycle (ex_sfu_start). The operands are held; in the
    // last cycle the result is ready and the instruction moves on. Multiply, square and
    // square root take 8 cycles, divide and modulo take 10 cycles.
    // While ex_stall is 1, PC, IF/ID and ID/EX hold and EX/WB gets a bubble.
    // ---------------------------------------------------------------------
    localparam [0:3] SFU_LAST_CNT = 4'd7;     // value of ex_sfu_cnt in the last cycle (mul, sqrt)
    localparam [0:3] DIV_LAST_CNT = 4'd9;     // value of ex_sfu_cnt in the last cycle (div, mod)

    reg  ex_is_sfu;                 // the instruction in EX is an SFU instruction
    reg  ex_is_div;                 // the instruction in EX is VDIV or VMOD
    wire [0:3] ex_last_cnt;         // value of ex_sfu_cnt in the last cycle of this instruction
    wire ex_sfu_start;              // first EX cycle of an SFU instruction
    wire ex_stall;                  // the SFU result is not ready yet

    always @(*) begin
        case (id_ex_func)
            6'b001000,    // VMULEU
            6'b001001,    // VMULOU
            6'b001110,    // VDIV
            6'b001111,    // VMOD
            6'b010000,    // VSQEU
            6'b010001,    // VSQOU
            6'b010010: begin    // VSQRT
                ex_is_sfu = 1'b1;
            end
            default: begin
                ex_is_sfu = 1'b0;
            end
        endcase
        case (id_ex_func)
            6'b001110,    // VDIV
            6'b001111: begin    // VMOD
                ex_is_div = 1'b1;
            end
            default: begin
                ex_is_div = 1'b0;
            end
        endcase
    end

    assign ex_last_cnt  = ex_is_div ? DIV_LAST_CNT : SFU_LAST_CNT;
    assign ex_sfu_start = ex_is_sfu && (ex_sfu_cnt == 4'd0);
    assign ex_stall     = ex_is_sfu && (ex_sfu_cnt != ex_last_cnt);

    // ---------------------------------------------------------------------
    // ID stage: decode, register read, WB->ID forwarding, branch decision
    // ---------------------------------------------------------------------
    wire        id_regWrEn;
    wire        id_isLoad;
    wire [0:7]  id_byteEn;
    wire        id_memEn;
    wire        id_memWrEn;
    wire        id_isBeqz;
    wire        id_isBnez;
    wire [0:4]  id_srcA;
    wire [0:4]  id_srcB;
    wire [0:5]  id_func;
    wire [0:1]  id_ww;

    decoder u_decoder (
        .inst    (if_id_inst),
        .regWrEn (id_regWrEn),
        .isLoad  (id_isLoad),
        .byteEn  (id_byteEn),
        .memEn   (id_memEn),
        .memWrEn (id_memWrEn),
        .isBeqz  (id_isBeqz),
        .isBnez  (id_isBnez),
        .srcA    (id_srcA),
        .srcB    (id_srcB),
        .func    (id_func),
        .ww      (id_ww)
    );

    // NIC access: VLD or VSD whose address has bits 16 and 17 set (immediate[0:1] = 11).
    // id_memEn is needed: a branch target in bits 16-31 may also start with 11.
    wire id_isNic;
    assign id_isNic = id_memEn && if_id_inst[16] && if_id_inst[17];

    // Reads are asynchronous and return the OLD value if WB is writing the same register now
    wire [0:63] rf_data0;           // register file read port 0 (rA), not forwarded
    wire [0:63] rf_data1;           // register file read port 1 (rB, or rD for VSD and branches)

    register_file u_rf (
        .clk      (clk),
        .reset    (reset),
        .wrEn     (ex_wb_regWrEn),
        .wrAddr   (ex_wb_rd),
        .wrData   (wb_data),
        .wrByteEn (ex_wb_byteEn),
        .rdAddr0  (id_srcA),
        .rdData0  (rf_data0),
        .rdAddr1  (id_srcB),
        .rdData1  (rf_data1)
    );

    // WB->ID forwarding (producer and consumer are 2 instructions apart):
    // the instruction in WB writes a register that ID reads, so take wb_data instead of the
    // old register file value. Only the bytes selected by wb_mask are replaced.
    // (An unused source is r0 and regWrEn is never set for r0, so there is no false match.)
    wire        id_fwdA;
    wire        id_fwdB;
    wire [0:63] id_opA;             // operand A after forwarding
    wire [0:63] id_opB;             // operand B after forwarding

    assign id_fwdA = ex_wb_regWrEn && (ex_wb_rd == id_srcA);
    assign id_fwdB = ex_wb_regWrEn && (ex_wb_rd == id_srcB);
    assign id_opA = id_fwdA ? ((wb_data & wb_mask) | (rf_data0 & ~wb_mask)) : rf_data0;
    assign id_opB = id_fwdB ? ((wb_data & wb_mask) | (rf_data1 & ~wb_mask)) : rf_data1;

    // Branch decision. The branch is decided in ID (rD is read through port 1).
    wire id_taken;                  // branch condition is true
    wire id_stall;                  // branch needs rD from the instruction in EX
    wire id_flush;                  // take the branch now

    // VBEZ: the whole 64-bit rD is 0. VBNEZ: any bit of rD is 1.
    assign id_taken = (id_isBeqz && (id_opB == 64'd0)) || (id_isBnez && (id_opB != 64'd0));
    // The instruction in EX writes the register the branch needs, and its result is not
    // ready yet. Wait one cycle: IF and ID hold, a bubble goes into EX. The next cycle the
    // producer is in WB and WB->ID forwarding supplies the value.
    // (No r0 check: regWrEn is never set for r0.)
    assign id_stall = (id_isBeqz || id_isBnez) && id_ex_regWrEn && (id_ex_rd == id_srcB);
    // A taken result computed during a stall is not valid. (The if/else order in the
    // register update already gives stall priority; the !id_stall only states the intent.)
    // While EX waits for the SFU, ID is frozen: the branch is decided after the stall.
    assign id_flush = id_taken && !id_stall && !ex_stall;

    // ---------------------------------------------------------------------
    // EX/MEM stage: WB->EX forwarding, ALU and SFU, data memory port
    // ---------------------------------------------------------------------
    // WB->EX forwarding (producer and consumer are next to each other): when the consumer
    // was in ID the producer was in EX, so the value read in ID is stale. Now the producer
    // is in WB; replace the stale bytes with wb_data.
    wire        ex_fwdA;
    wire        ex_fwdB;
    wire [0:63] ex_opA;             // operand A after forwarding
    wire [0:63] ex_opB;             // operand B after forwarding

    assign ex_fwdA = ex_wb_regWrEn && (ex_wb_rd == id_ex_srcA);
    assign ex_fwdB = ex_wb_regWrEn && (ex_wb_rd == id_ex_srcB);
    assign ex_opA = ex_fwdA ? ((wb_data & wb_mask) | (id_ex_opA & ~wb_mask)) : id_ex_opA;
    assign ex_opB = ex_fwdB ? ((wb_data & wb_mask) | (id_ex_opB & ~wb_mask)) : id_ex_opB;

    wire [0:63] alu_result;
    wire [0:63] sfu_result;
    wire [0:63] ex_result;

    alu u_alu (
        .a      (ex_opA),
        .b      (ex_opB),
        .func   (id_ex_func),
        .ww     (id_ex_ww),
        .result (alu_result)
    );

    sfu u_sfu (
        .clk    (clk),
        .reset  (reset),
        .start  (ex_sfu_start),
        .a      (ex_opA),
        .b      (ex_opB),
        .func   (id_ex_func),
        .ww     (id_ex_ww),
        .result (sfu_result)
    );

    // Each unit outputs 0 for functions that are not its own (default branch of its case),
    // so at most one result is nonzero and OR picks the right one.
    // NOP, VLD, VSD and bubbles have func = 0, so ex_result = 0 for them.
    assign ex_result = alu_result | sfu_result;

    // Data memory port, driven from the ID/EX register. The memory samples these signals at
    // the end of the EX cycle: a store is written then, load data appears on d_in in the
    // next (WB) cycle.
    // While EX waits for an SFU result the fetched word is not used (IF/ID holds). The address
    // of the instruction in ID is shown instead of pc, so the word after the instructions in
    // ID and EX is not presented to the memory earlier than in a design without the stall.
    assign pc_out   = ex_stall ? (pc - 32'd4) : pc;
    assign addr_out = {16'd0, id_ex_imm};   // the memory uses addr_out[24:31] = low 8 bits of imm
    assign memEn    = id_ex_memEn;
    assign memWrEn  = id_ex_memWrEn;
    // VSD stores rD, which is read through port 1. Use the forwarded value: rD may be the
    // result of the previous instruction.
    assign d_out    = ex_opB;

    // NIC port, driven like the data memory port (sampled by the NIC at the end of the EX cycle)
    assign nicEn    = id_ex_nicEn;
    assign nicWrEn  = id_ex_nicWrEn;
    assign addr_nic = id_ex_imm[14:15];     // addr_out[30:31]
    assign din_nic  = ex_opB;               // same store data as d_out (forwarded rD)

    // ---------------------------------------------------------------------
    // Register updates
    // ---------------------------------------------------------------------
    always @(posedge clk) begin
        if (reset) begin
            pc            <= 32'd0;
            if_id_inst    <= 32'd0;
            id_ex_regWrEn <= 1'b0;
            id_ex_isLoad  <= 1'b0;
            id_ex_byteEn  <= 8'd0;
            id_ex_memEn   <= 1'b0;
            id_ex_memWrEn <= 1'b0;
            id_ex_nicEn   <= 1'b0;
            id_ex_nicWrEn <= 1'b0;
            id_ex_func    <= 6'd0;
            id_ex_ww      <= 2'd0;
            id_ex_srcA    <= 5'd0;
            id_ex_srcB    <= 5'd0;
            id_ex_rd      <= 5'd0;
            id_ex_opA     <= 64'd0;
            id_ex_opB     <= 64'd0;
            id_ex_imm     <= 16'd0;
            ex_wb_regWrEn <= 1'b0;
            ex_wb_isLoad  <= 1'b0;
            ex_wb_isNic   <= 1'b0;
            ex_wb_byteEn  <= 8'd0;
            ex_wb_rd      <= 5'd0;
            ex_wb_result  <= 64'd0;
            ex_sfu_cnt    <= 4'd0;
        end else begin
            // PC and IF/ID. Priority: EX stall, branch stall, taken branch, normal fetch.
            if (ex_stall) begin
                pc         <= pc;
                if_id_inst <= if_id_inst;
            end else if (id_stall) begin
                pc         <= pc;
                if_id_inst <= if_id_inst;
            end else if (id_flush) begin
                // Jump to the 16-bit absolute byte address in the branch. The instruction
                // fetched this cycle (after the branch) is dropped: all zeros decodes as NOP.
                pc         <= {16'd0, if_id_inst[16:31]};
                if_id_inst <= 32'd0;
            end else begin
                pc         <= pc + 32'd4;
                if_id_inst <= inst_in;
            end

            // ID/EX. On a stall the branch stays in ID, so EX gets a bubble (all zeros).
            // A taken branch itself goes on as a NOP: the decoder gives it no write or memory access.
            // During an EX stall ID/EX holds, but the forwarded operands replace the stored ones:
            // WB holds a bubble from the second stall cycle on, so the forwarding is gone by then.
            if (ex_stall) begin
                id_ex_regWrEn <= id_ex_regWrEn;
                id_ex_isLoad  <= id_ex_isLoad;
                id_ex_byteEn  <= id_ex_byteEn;
                id_ex_memEn   <= id_ex_memEn;
                id_ex_memWrEn <= id_ex_memWrEn;
                id_ex_nicEn   <= id_ex_nicEn;
                id_ex_nicWrEn <= id_ex_nicWrEn;
                id_ex_func    <= id_ex_func;
                id_ex_ww      <= id_ex_ww;
                id_ex_srcA    <= id_ex_srcA;
                id_ex_srcB    <= id_ex_srcB;
                id_ex_rd      <= id_ex_rd;
                id_ex_opA     <= ex_opA;
                id_ex_opB     <= ex_opB;
                id_ex_imm     <= id_ex_imm;
            end else if (id_stall) begin
                id_ex_regWrEn <= 1'b0;
                id_ex_isLoad  <= 1'b0;
                id_ex_byteEn  <= 8'd0;
                id_ex_memEn   <= 1'b0;
                id_ex_memWrEn <= 1'b0;
                id_ex_nicEn   <= 1'b0;
                id_ex_nicWrEn <= 1'b0;
                id_ex_func    <= 6'd0;
                id_ex_ww      <= 2'd0;
                id_ex_srcA    <= 5'd0;
                id_ex_srcB    <= 5'd0;
                id_ex_rd      <= 5'd0;
                id_ex_opA     <= 64'd0;
                id_ex_opB     <= 64'd0;
                id_ex_imm     <= 16'd0;
            end else begin
                id_ex_regWrEn <= id_regWrEn;
                id_ex_isLoad  <= id_isLoad;
                id_ex_byteEn  <= id_byteEn;
                id_ex_memEn   <= id_memEn & ~id_isNic;     // a NIC access is not a data memory access
                id_ex_memWrEn <= id_memWrEn & ~id_isNic;
                id_ex_nicEn   <= id_isNic;
                id_ex_nicWrEn <= id_memWrEn & id_isNic;
                id_ex_func    <= id_func;
                id_ex_ww      <= id_ww;
                id_ex_srcA    <= id_srcA;
                id_ex_srcB    <= id_srcB;
                id_ex_rd      <= if_id_inst[6:10];      // rD field (R-type and VLD)
                id_ex_opA     <= id_opA;
                id_ex_opB     <= id_opB;
                id_ex_imm     <= if_id_inst[16:31];     // address field (VLD and VSD)
            end

            // EX/WB: never flushed. While an SFU instruction waits in EX, WB gets a bubble;
            // otherwise every instruction in EX moves on.
            if (ex_stall) begin
                ex_wb_regWrEn <= 1'b0;
                ex_wb_isLoad  <= 1'b0;
                ex_wb_isNic   <= 1'b0;
                ex_wb_byteEn  <= 8'd0;
                ex_wb_rd      <= 5'd0;
                ex_wb_result  <= 64'd0;
            end else begin
                ex_wb_regWrEn <= id_ex_regWrEn;
                ex_wb_isLoad  <= id_ex_isLoad;
                ex_wb_isNic   <= id_ex_nicEn;
                ex_wb_byteEn  <= id_ex_byteEn;
                ex_wb_rd      <= id_ex_rd;
                ex_wb_result  <= ex_result;
            end

            // Cycles spent in EX by the current SFU instruction (0 in its first cycle)
            if (ex_stall) begin
                ex_sfu_cnt <= ex_sfu_cnt + 4'd1;
            end else begin
                ex_sfu_cnt <= 4'd0;
            end
        end
    end

endmodule
