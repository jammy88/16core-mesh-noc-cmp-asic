// SIMD ALU for the EX stage (combinational), with operand isolation.
// Handles AND, OR, XOR, NOT, MOV, ADD, SUB, SLL, SRL, SRA, RTTH on 8/16/32/64-bit subfields.
// MUL/DIV/SQ functions return 0 here; the sfu module handles them.
// ADD/SUB, shifts and RTTH only see operands while their function is selected; otherwise they
// get zero, so they do not switch when a, b or ww change. The simple logic functions are one
// gate per bit, so only their outputs are gated. Every unit outputs 0 when it is not selected,
// so the results are simply OR-ed together. An unknown or unused func (X, MUL/DIV/SQ) selects
// nothing and gives 0.
// Subfield 0 is the most significant one; bit 0 of a vector is its MSB.
module alu (
    input      [0:63] a,        // operand A (rA)
    input      [0:63] b,        // operand B (rB; per-subfield shift amounts for shifts)
    input      [0:5]  func,     // operation
    input      [0:1]  ww,       // 00 = 8, 01 = 16, 10 = 32, 11 = 64-bit subfields
    output reg [0:63] result
);
    // ---------------------------------------------------------------
    // Function decode. A case statement is used on purpose: an X on func
    // matches no item, so it falls to default and selects nothing.
    // ---------------------------------------------------------------
    reg op_and;
    reg op_or;
    reg op_xor;
    reg op_not;
    reg op_mov;
    reg op_add;
    reg op_sub;
    reg op_sll;
    reg op_srl;
    reg op_sra;
    reg op_rtth;

    always @(*) begin
        op_and = 1'b0;
        op_or = 1'b0;
        op_xor = 1'b0;
        op_not = 1'b0;
        op_mov = 1'b0;
        op_add = 1'b0;
        op_sub = 1'b0;
        op_sll = 1'b0;
        op_srl = 1'b0;
        op_sra = 1'b0;
        op_rtth = 1'b0;
        case (func)
            6'b000001: begin
                op_and = 1'b1;
            end
            6'b000010: begin
                op_or = 1'b1;
            end
            6'b000011: begin
                op_xor = 1'b1;
            end
            6'b000100: begin
                op_not = 1'b1;
            end
            6'b000101: begin
                op_mov = 1'b1;
            end
            6'b000110: begin
                op_add = 1'b1;
            end
            6'b000111: begin
                op_sub = 1'b1;
            end
            6'b001010: begin
                op_sll = 1'b1;
            end
            6'b001011: begin
                op_srl = 1'b1;
            end
            6'b001100: begin
                op_sra = 1'b1;
            end
            6'b001101: begin
                op_rtth = 1'b1;
            end
            default: begin
                // MUL/DIV/SQ functions are done in the sfu; nothing selected here
            end
        endcase
    end

    wire add_en;     // ADD or SUB selected
    wire shift_en;   // SLL, SRL or SRA selected
    assign add_en = op_add | op_sub;
    assign shift_en = op_sll | op_srl | op_sra;

    // ---------------------------------------------------------------
    // AND, OR, XOR, NOT, MOV: each result is gated to 0 when not selected
    // ---------------------------------------------------------------
    reg [0:63] logic_result;   // result of the selected simple logic function, else 0

    always @(*) begin
        logic_result = ((a & b) & {64{op_and}}) |
                       ((a | b) & {64{op_or}}) |
                       ((a ^ b) & {64{op_xor}}) |
                       (~a & {64{op_not}}) |
                       (a & {64{op_mov}});
    end

    // ---------------------------------------------------------------
    // ADD / SUB: one 64-bit adder, carries blocked at subfield borders
    //   1. clear the MSB of every subfield, so no carry can leave a subfield
    //   2. add; the carry into each MSB position ends up in that bit
    //   3. XOR the cleared MSBs back in to finish the MSB sum bit
    // SUB is a + ~b + 1, with the +1 added once per subfield.
    // The adder inputs are zero unless ADD or SUB is selected.
    // ---------------------------------------------------------------
    wire [0:63] add_a;       // operand A of the adder, 0 when not selected
    wire [0:63] add_b;       // operand B of the adder, 0 when not selected
    wire [0:1]  add_ww;      // width of the adder, 0 when not selected
    assign add_a = a & {64{add_en}};
    assign add_b = b & {64{add_en}};
    assign add_ww = ww & {2{add_en}};

    reg [0:63] msb_mask;     // 1 at the MSB of every subfield
    reg [0:63] lsb_mask;     // 1 at the LSB of every subfield
    reg [0:63] bx;           // operand actually added: b for ADD, ~b for SUB
    reg [0:63] partial_sum;  // sum of the low bits of each subfield (MSBs not added yet)
    reg [0:63] add_result;   // final ADD or SUB result, 0 when not selected

    always @(*) begin
        msb_mask = 64'd0;
        lsb_mask = 64'd0;
        // Masks for the current subfield width
        case (add_ww)
            2'b00: begin
                msb_mask = 64'h8080808080808080;
                lsb_mask = 64'h0101010101010101;
            end
            2'b01: begin
                msb_mask = 64'h8000800080008000;
                lsb_mask = 64'h0001000100010001;
            end
            2'b10: begin
                msb_mask = 64'h8000000080000000;
                lsb_mask = 64'h0000000100000001;
            end
            2'b11: begin
                msb_mask = 64'h8000000000000000;
                lsb_mask = 64'h0000000000000001;
            end
        endcase
        bx = op_sub ? ~add_b : add_b;
        // Steps 1 and 2: MSBs cleared, +1 per subfield for SUB
        partial_sum = (add_a & ~msb_mask) + (bx & ~msb_mask) + (op_sub ? lsb_mask : 64'd0);
        // Step 3: MSB sum bit = a_msb ^ bx_msb ^ carry_in (carry_in is already in partial_sum)
        add_result = partial_sum ^ ((add_a ^ bx) & msb_mask);
    end

    // ---------------------------------------------------------------
    // SLL / SRL / SRA: one 64-bit, 6-stage shifter, walls at subfield borders
    // Stage k moves data by d = 2^k positions when shift-amount bit k of
    // that bit's own subfield is 1. The shift amount of a subfield is the
    // low 3/4/5/6 bits of the same subfield of b.
    // Left shift takes bit i from bit i + d, right shift from bit i - d.
    // A source outside the subfield is replaced by 0 (SLL, SRL) or by the
    // sign bit of the subfield (SRA).
    // The shifter inputs are zero unless a shift is selected.
    // ---------------------------------------------------------------
    wire [0:63] shift_a;     // data of the shifter, 0 when not selected
    wire [0:63] shift_b;     // shift amounts of the shifter, 0 when not selected
    wire [0:1]  shift_ww;    // width of the shifter, 0 when not selected
    assign shift_a = a & {64{shift_en}};
    assign shift_b = b & {64{shift_en}};
    assign shift_ww = ww & {2{shift_en}};

    reg        is_left;         // SLL
    reg        is_arith;        // SRA
    reg [0:63] cur;             // data entering the current stage
    reg [0:63] nxt;             // data leaving the current stage
    reg [0:63] shl;             // cur moved d positions toward the MSB (index i takes cur[i + d])
    reg [0:63] shr;             // cur moved d positions toward the LSB (index i takes cur[i - d])
    reg [0:63] shift_result;    // result after all 6 stages, 0 when not selected
    reg        do_shift;        // this bit's subfield has shift-amount bit k set
    reg        can_take_left;   // left neighbor (i + d) is in the same subfield
    reg        can_take_right;  // right neighbor (i - d) is in the same subfield
    reg        fill_bit;        // bit shifted in from outside the subfield
    integer    i;               // bit number, 0 to 63
    integer    k;               // stage number, 0 to 5
    integer    d;               // distance moved by stage k (2^k)

    always @(*) begin
        is_left = op_sll;
        is_arith = op_sra;
        cur = shift_a;
        nxt = shift_a;
        for (k = 0; k < 6; k = k + 1) begin
            d = 1 << k;
            shl = cur << d;
            shr = cur >> d;
            for (i = 0; i < 64; i = i + 1) begin
                do_shift = 1'b0;
                can_take_left = 1'b0;
                can_take_right = 1'b0;
                fill_bit = 1'b0;
                // Per-bit controls for the current subfield width.
                // (i % w) is the position inside the subfield, 0 = its MSB.
                case (shift_ww)
                    2'b00: begin
                        // Amount bit k is k places left of the subfield LSB; only 3 bits are used
                        do_shift = (k < 3) ? shift_b[(i / 8) * 8 + 7 - k] : 1'b0;
                        can_take_left = ((i % 8) + d) < 8;
                        can_take_right = (i % 8) >= d;
                        fill_bit = is_arith ? shift_a[(i / 8) * 8] : 1'b0;
                    end
                    2'b01: begin
                        do_shift = (k < 4) ? shift_b[(i / 16) * 16 + 15 - k] : 1'b0;
                        can_take_left = ((i % 16) + d) < 16;
                        can_take_right = (i % 16) >= d;
                        fill_bit = is_arith ? shift_a[(i / 16) * 16] : 1'b0;
                    end
                    2'b10: begin
                        do_shift = (k < 5) ? shift_b[(i / 32) * 32 + 31 - k] : 1'b0;
                        can_take_left = ((i % 32) + d) < 32;
                        can_take_right = (i % 32) >= d;
                        fill_bit = is_arith ? shift_a[(i / 32) * 32] : 1'b0;
                    end
                    2'b11: begin
                        do_shift = shift_b[63 - k];
                        can_take_left = (i + d) < 64;
                        can_take_right = i >= d;
                        fill_bit = is_arith ? shift_a[0] : 1'b0;
                    end
                endcase
                // Pick the new value of bit i for this stage
                if (do_shift == 1'b0) begin
                    nxt[i] = cur[i];            // this subfield does not shift in this stage
                end else if (is_left) begin
                    if (can_take_left) begin
                        nxt[i] = shl[i];        // copy the neighbor d places to the right (index i + d)
                    end else begin
                        nxt[i] = 1'b0;          // would cross the subfield border
                    end
                end else begin
                    if (can_take_right) begin
                        nxt[i] = shr[i];        // copy the neighbor d places to the left (index i - d)
                    end else begin
                        nxt[i] = fill_bit;      // would cross the subfield border
                    end
                end
            end
            cur = nxt;                          // output of stage k feeds stage k + 1
        end
        shift_result = cur;
    end

    // ---------------------------------------------------------------
    // RTTH: swap the two halves of every subfield
    // The inputs are zero unless RTTH is selected.
    // ---------------------------------------------------------------
    wire [0:63] rtth_a;       // data of RTTH, 0 when not selected
    wire [0:1]  rtth_ww;      // width of RTTH, 0 when not selected
    assign rtth_a = a & {64{op_rtth}};
    assign rtth_ww = ww & {2{op_rtth}};

    reg [0:63] rtth_result;   // every subfield with its left and right halves swapped
    integer    s;             // subfield number

    always @(*) begin
        rtth_result = 64'd0;
        case (rtth_ww)
            2'b00: begin    // 8 bytes, swap the 4-bit halves
                for (s = 0; s < 8; s = s + 1) begin
                    rtth_result[8 * s +: 8] = {rtth_a[8 * s + 4 +: 4], rtth_a[8 * s +: 4]};
                end
            end
            2'b01: begin    // 4 halfwords, swap the bytes
                for (s = 0; s < 4; s = s + 1) begin
                    rtth_result[16 * s +: 16] = {rtth_a[16 * s + 8 +: 8], rtth_a[16 * s +: 8]};
                end
            end
            2'b10: begin    // 2 words, swap the 16-bit halves
                for (s = 0; s < 2; s = s + 1) begin
                    rtth_result[32 * s +: 32] = {rtth_a[32 * s + 16 +: 16], rtth_a[32 * s +: 16]};
                end
            end
            2'b11: begin    // 1 double word, swap the 32-bit halves
                rtth_result = {rtth_a[32:63], rtth_a[0:31]};
            end
        endcase
    end

    // ---------------------------------------------------------------
    // Result: every unit that is not selected outputs 0, so OR picks the active one
    // ---------------------------------------------------------------
    always @(*) begin
        result = logic_result | add_result | shift_result | rtth_result;
    end

endmodule
