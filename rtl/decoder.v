// Instruction decoder for the ID stage (combinational).
// Every output defaults to its NOP value, so illegal instructions and X decode as NOP.
module decoder (
    input      [0:31] inst,       // instruction from IF/ID
    output reg        regWrEn,    // writes the register file (rD != 0)
    output reg        isLoad,     // write-back data is load data
    output reg [0:7]  byteEn,     // bytes of rD to write (from PPP)
    output reg        memEn,      // data memory access (VLD or VSD)
    output reg        memWrEn,    // data memory write (VSD)
    output reg        isBeqz,     // VBEZ
    output reg        isBnez,     // VBNEZ
    output reg [0:4]  srcA,       // read port 0 address
    output reg [0:4]  srcB,       // read port 1 address (rD for VSD and branches)
    output reg [0:5]  func,       // ALU/SFU operation
    output reg [0:1]  ww          // operand width
);

    reg        rtype_legal;     // legal R-type instruction
    reg        rtype_use_rb;    // R-type instruction that reads rB
    reg [0:7]  ppp_byte_en;     // byte enables from PPP (00 = reserved PPP)

    always @(*) begin
        // NOP values
        regWrEn = 1'b0;
        isLoad = 1'b0;
        byteEn = 8'h00;
        memEn = 1'b0;
        memWrEn = 1'b0;
        isBeqz = 1'b0;
        isBnez = 1'b0;
        srcA = 5'd0;
        srcB = 5'd0;
        func = 6'd0;
        ww = 2'd0;
        rtype_legal = 1'b0;
        rtype_use_rb = 1'b0;
        ppp_byte_en = 8'h00;

        case (inst[0:5])
            6'b101010: begin    // R-type
                case (inst[21:23])
                    3'b000: ppp_byte_en = 8'hFF;    // a: all bytes
                    3'b001: ppp_byte_en = 8'hF0;    // u: upper 32 bits
                    3'b010: ppp_byte_en = 8'h0F;    // d: lower 32 bits
                    3'b011: ppp_byte_en = 8'hAA;    // e: even bytes
                    3'b100: ppp_byte_en = 8'h55;    // o: odd bytes
                    default: ppp_byte_en = 8'h00;   // reserved PPP
                endcase

                case (inst[26:31])
                    // two source registers
                    6'b000001,    // VAND
                    6'b000010,    // VOR
                    6'b000011,    // VXOR
                    6'b000110,    // VADD
                    6'b000111,    // VSUB
                    6'b001010,    // VSLL
                    6'b001011,    // VSRL
                    6'b001100,    // VSRA
                    6'b001110,    // VDIV
                    6'b001111: begin    // VMOD
                        rtype_legal = 1'b1;
                        rtype_use_rb = 1'b1;
                    end
                    // one source register
                    6'b000100,    // VNOT
                    6'b000101,    // VMOV
                    6'b001101,    // VRTTH
                    6'b010010: begin    // VSQRT
                        rtype_legal = 1'b1;
                        rtype_use_rb = 1'b0;
                    end
                    // multiply, two sources (WW = d is illegal)
                    6'b001000,    // VMULEU
                    6'b001001: begin    // VMULOU
                        rtype_legal = (inst[24:25] != 2'b11);
                        rtype_use_rb = 1'b1;
                    end
                    // square, one source (WW = d is illegal)
                    6'b010000,    // VSQEU
                    6'b010001: begin    // VSQOU
                        rtype_legal = (inst[24:25] != 2'b11);
                        rtype_use_rb = 1'b0;
                    end
                    default: begin
                        rtype_legal = 1'b0;
                        rtype_use_rb = 1'b0;
                    end
                endcase

                if (rtype_legal && (ppp_byte_en != 8'h00)) begin
                    regWrEn = (inst[6:10] != 5'd0);
                    isLoad = 1'b0;
                    byteEn = ppp_byte_en;
                    memEn = 1'b0;
                    memWrEn = 1'b0;
                    isBeqz = 1'b0;
                    isBnez = 1'b0;
                    srcA = inst[11:15];
                    if (rtype_use_rb) begin
                        srcB = inst[16:20];
                    end else begin
                        srcB = 5'd0;
                    end
                    func = inst[26:31];
                    ww = inst[24:25];
                end else begin    // illegal R-type
                    regWrEn = 1'b0;
                    isLoad = 1'b0;
                    byteEn = 8'h00;
                    memEn = 1'b0;
                    memWrEn = 1'b0;
                    isBeqz = 1'b0;
                    isBnez = 1'b0;
                    srcA = 5'd0;
                    srcB = 5'd0;
                    func = 6'd0;
                    ww = 2'd0;
                end
            end
            6'b100000: begin    // VLD rD, imm
                regWrEn = (inst[6:10] != 5'd0);
                isLoad = 1'b1;
                byteEn = 8'hFF;
                memEn = 1'b1;
                memWrEn = 1'b0;
                isBeqz = 1'b0;
                isBnez = 1'b0;
                srcA = 5'd0;
                srcB = 5'd0;
                func = 6'd0;
                ww = 2'd0;
            end
            6'b100001: begin    // VSD rD, imm
                regWrEn = 1'b0;
                isLoad = 1'b0;
                byteEn = 8'h00;
                memEn = 1'b1;
                memWrEn = 1'b1;
                isBeqz = 1'b0;
                isBnez = 1'b0;
                srcA = 5'd0;
                srcB = inst[6:10];
                func = 6'd0;
                ww = 2'd0;
            end
            6'b100010: begin    // VBEZ rD, target
                regWrEn = 1'b0;
                isLoad = 1'b0;
                byteEn = 8'h00;
                memEn = 1'b0;
                memWrEn = 1'b0;
                isBeqz = 1'b1;
                isBnez = 1'b0;
                srcA = 5'd0;
                srcB = inst[6:10];
                func = 6'd0;
                ww = 2'd0;
            end
            6'b100011: begin    // VBNEZ rD, target
                regWrEn = 1'b0;
                isLoad = 1'b0;
                byteEn = 8'h00;
                memEn = 1'b0;
                memWrEn = 1'b0;
                isBeqz = 1'b0;
                isBnez = 1'b1;
                srcA = 5'd0;
                srcB = inst[6:10];
                func = 6'd0;
                ww = 2'd0;
            end
            default: begin      // VNOP, illegal, 00000000, X
                regWrEn = 1'b0;
                isLoad = 1'b0;
                byteEn = 8'h00;
                memEn = 1'b0;
                memWrEn = 1'b0;
                isBeqz = 1'b0;
                isBnez = 1'b0;
                srcA = 5'd0;
                srcB = 5'd0;
                func = 6'd0;
                ww = 2'd0;
            end
        endcase
    end

endmodule
