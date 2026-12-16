// SIMD special function unit for the EX stage (sequential DesignWare units).
// Handles VMULEU, VMULOU, VSQEU, VSQOU, VDIV, VMOD and VSQRT.
// Every other function returns 0 (the alu module handles those).
// start is high in the first EX cycle of an SFU instruction. a, b, func and ww must stay
// constant until the result is used: valid in cycle 7 (mul, sqrt) or cycle 9 (div, mod),
// counted from the start cycle as cycle 0.
module sfu (
    input             clk,
    input             reset,    // synchronous, active high
    input             start,    // 1 in the first EX cycle of an SFU instruction
    input      [0:63] a,        // operand A (rA)
    input      [0:63] b,        // operand B (rB)
    input      [0:5]  func,     // operation
    input      [0:1]  ww,       // 00 = 8, 01 = 16, 10 = 32, 11 = 64-bit subfields
    output reg [0:63] result
);
    // num_cyc of the sequential units (result visible in cycle num_cyc + input_mode)
    parameter MUL_CYC   = 7;    // multiplier, registered output, inputs held
    parameter SQRT_CYC  = 7;    // square root of 16, 32 and 64 bits
    parameter SQRT8_CYC = 4;    // square root of 8 bits (largest legal value)
    parameter DIV_CYC   = 8;    // divider, registered inputs

    wire rst_n;                 // active-low synchronous reset of the units
    assign rst_n = ~reset;

    integer i;                  // subfield number in always blocks
    genvar  g;                  // subfield number in generate loops

    // ---------------------------------------------------------------
    // Multiply and square: even or odd subfields, product is twice as wide
    // ---------------------------------------------------------------
    reg        is_odd;        // MULOU or SQOU: use subfields 1, 3, 5, ...
    reg        is_square;     // SQEU or SQOU: both factors come from a
    reg [0:63] mul_src;       // second factor: b for multiply, a for square
    reg [0:31] mul_a_8;       // four 8-bit first factors
    reg [0:31] mul_b_8;       // four 8-bit second factors
    reg [0:31] mul_a_16;      // two 16-bit first factors
    reg [0:31] mul_b_16;      // two 16-bit second factors
    reg [0:31] mul_a_32;      // one 32-bit first factor
    reg [0:31] mul_b_32;      // one 32-bit second factor

    always @(*) begin
        is_odd = (func == 6'b001001) || (func == 6'b010001);
        is_square = (func == 6'b010000) || (func == 6'b010001);
        mul_src = is_square ? a : b;
        mul_a_8 = 32'd0;
        mul_b_8 = 32'd0;
        mul_a_16 = 32'd0;
        mul_b_16 = 32'd0;
        // Product i uses subfield (2i + is_odd) of a and mul_src
        for (i = 0; i < 4; i = i + 1) begin
            mul_a_8[8 * i +: 8] = a[8 * (2 * i + is_odd) +: 8];
            mul_b_8[8 * i +: 8] = mul_src[8 * (2 * i + is_odd) +: 8];
        end
        for (i = 0; i < 2; i = i + 1) begin
            mul_a_16[16 * i +: 16] = a[16 * (2 * i + is_odd) +: 16];
            mul_b_16[16 * i +: 16] = mul_src[16 * (2 * i + is_odd) +: 16];
        end
        mul_a_32 = a[32 * is_odd +: 32];
        mul_b_32 = mul_src[32 * is_odd +: 32];
    end

    wire [0:63] mul_8;        // four 8x8 products (16 bits each)
    wire [0:63] mul_16;       // two 16x16 products (32 bits each)
    wire [0:63] mul_32;       // one 32x32 product (64 bits)

    generate
        for (g = 0; g < 4; g = g + 1) begin : mul_8_g
            DW_mult_seq #(
                .a_width     (8),
                .b_width     (8),
                .tc_mode     (0),
                .num_cyc     (MUL_CYC),
                .rst_mode    (1),
                .input_mode  (0),
                .output_mode (1),
                .early_start (0)
            ) u_mult (
                .clk      (clk),
                .rst_n    (rst_n),
                .hold     (1'b0),
                .start    (start),
                .a        (mul_a_8[8 * g +: 8]),
                .b        (mul_b_8[8 * g +: 8]),
                .complete (),
                .product  (mul_8[16 * g +: 16])
            );
        end
        for (g = 0; g < 2; g = g + 1) begin : mul_16_g
            DW_mult_seq #(
                .a_width     (16),
                .b_width     (16),
                .tc_mode     (0),
                .num_cyc     (MUL_CYC),
                .rst_mode    (1),
                .input_mode  (0),
                .output_mode (1),
                .early_start (0)
            ) u_mult (
                .clk      (clk),
                .rst_n    (rst_n),
                .hold     (1'b0),
                .start    (start),
                .a        (mul_a_16[16 * g +: 16]),
                .b        (mul_b_16[16 * g +: 16]),
                .complete (),
                .product  (mul_16[32 * g +: 32])
            );
        end
    endgenerate

    DW_mult_seq #(
        .a_width     (32),
        .b_width     (32),
        .tc_mode     (0),
        .num_cyc     (MUL_CYC),
        .rst_mode    (1),
        .input_mode  (0),
        .output_mode (1),
        .early_start (0)
    ) u_mult_32 (
        .clk      (clk),
        .rst_n    (rst_n),
        .hold     (1'b0),
        .start    (start),
        .a        (mul_a_32),
        .b        (mul_b_32),
        .complete (),
        .product  (mul_32)
    );

    reg [0:63] mul_result;    // product set that matches ww

    always @(*) begin
        case (ww)
            2'b00: begin
                mul_result = mul_8;
            end
            2'b01: begin
                mul_result = mul_16;
            end
            2'b10: begin
                mul_result = mul_32;
            end
            default: begin
                mul_result = 64'd0;    // WW = d is illegal for multiply and square
            end
        endcase
    end

    // ---------------------------------------------------------------
    // Divide and modulo: one DW_div_seq per subfield (unsigned)
    // Divide by zero: quotient is all ones, remainder is a (DW_div behavior)
    // ---------------------------------------------------------------
    wire [0:63] quot_8;       // quotients of the eight 8-bit dividers
    wire [0:63] rem_8;        // remainders of the eight 8-bit dividers
    wire [0:63] quot_16;      // four 16-bit dividers
    wire [0:63] rem_16;
    wire [0:63] quot_32;      // two 32-bit dividers
    wire [0:63] rem_32;
    wire [0:63] quot_64;      // one 64-bit divider
    wire [0:63] rem_64;

    generate
        // Eight 8-bit dividers, divider g works on byte g
        for (g = 0; g < 8; g = g + 1) begin : div_8
            DW_div_seq #(
                .a_width     (8),
                .b_width     (8),
                .tc_mode     (0),
                .num_cyc     (DIV_CYC),
                .rst_mode    (1),
                .input_mode  (1),
                .output_mode (1),
                .early_start (0)
            ) u_div (
                .clk         (clk),
                .rst_n       (rst_n),
                .hold        (1'b0),
                .start       (start),
                .a           (a[8 * g +: 8]),
                .b           (b[8 * g +: 8]),
                .complete    (),
                .divide_by_0 (),
                .quotient    (quot_8[8 * g +: 8]),
                .remainder   (rem_8[8 * g +: 8])
            );
        end
        // Four 16-bit dividers
        for (g = 0; g < 4; g = g + 1) begin : div_16
            DW_div_seq #(
                .a_width     (16),
                .b_width     (16),
                .tc_mode     (0),
                .num_cyc     (DIV_CYC),
                .rst_mode    (1),
                .input_mode  (1),
                .output_mode (1),
                .early_start (0)
            ) u_div (
                .clk         (clk),
                .rst_n       (rst_n),
                .hold        (1'b0),
                .start       (start),
                .a           (a[16 * g +: 16]),
                .b           (b[16 * g +: 16]),
                .complete    (),
                .divide_by_0 (),
                .quotient    (quot_16[16 * g +: 16]),
                .remainder   (rem_16[16 * g +: 16])
            );
        end
        // Two 32-bit dividers
        for (g = 0; g < 2; g = g + 1) begin : div_32
            DW_div_seq #(
                .a_width     (32),
                .b_width     (32),
                .tc_mode     (0),
                .num_cyc     (DIV_CYC),
                .rst_mode    (1),
                .input_mode  (1),
                .output_mode (1),
                .early_start (0)
            ) u_div (
                .clk         (clk),
                .rst_n       (rst_n),
                .hold        (1'b0),
                .start       (start),
                .a           (a[32 * g +: 32]),
                .b           (b[32 * g +: 32]),
                .complete    (),
                .divide_by_0 (),
                .quotient    (quot_32[32 * g +: 32]),
                .remainder   (rem_32[32 * g +: 32])
            );
        end
    endgenerate

    // One 64-bit divider
    DW_div_seq #(
        .a_width     (64),
        .b_width     (64),
        .tc_mode     (0),
        .num_cyc     (DIV_CYC),
        .rst_mode    (1),
        .input_mode  (1),
        .output_mode (1),
        .early_start (0)
    ) u_div_64 (
        .clk         (clk),
        .rst_n       (rst_n),
        .hold        (1'b0),
        .start       (start),
        .a           (a),
        .b           (b),
        .complete    (),
        .divide_by_0 (),
        .quotient    (quot_64),
        .remainder   (rem_64)
    );

    reg [0:63] div_result;    // quotients for the current ww
    reg [0:63] mod_result;    // remainders for the current ww

    always @(*) begin
        div_result = 64'd0;
        mod_result = 64'd0;
        case (ww)
            2'b00: begin
                div_result = quot_8;
                mod_result = rem_8;
            end
            2'b01: begin
                div_result = quot_16;
                mod_result = rem_16;
            end
            2'b10: begin
                div_result = quot_32;
                mod_result = rem_32;
            end
            2'b11: begin
                div_result = quot_64;
                mod_result = rem_64;
            end
        endcase
    end

    // ---------------------------------------------------------------
    // Square root: one DW_sqrt_seq per subfield (unsigned, rounded down)
    // The root has half the width; the upper half of each subfield is 0.
    // ---------------------------------------------------------------
    wire [0:63] sqrt_8;       // roots of the eight bytes, zero-extended to 8 bits
    wire [0:63] sqrt_16;      // roots of the four halfwords
    wire [0:63] sqrt_32;      // roots of the two words
    wire [0:63] sqrt_64;      // root of the whole double word

    generate
        // Eight 8-bit square roots (4-bit root each)
        for (g = 0; g < 8; g = g + 1) begin : sqrt_8_g
            wire [3:0] root;
            DW_sqrt_seq #(
                .width       (8),
                .tc_mode     (0),
                .num_cyc     (SQRT8_CYC),
                .rst_mode    (1),
                .input_mode  (0),
                .output_mode (1),
                .early_start (0)
            ) u_sqrt (
                .clk      (clk),
                .rst_n    (rst_n),
                .hold     (1'b0),
                .start    (start),
                .a        (a[8 * g +: 8]),
                .complete (),
                .root     (root)
            );
            assign sqrt_8[8 * g +: 8] = {4'd0, root};
        end
        // Four 16-bit square roots (8-bit root each)
        for (g = 0; g < 4; g = g + 1) begin : sqrt_16_g
            wire [7:0] root;
            DW_sqrt_seq #(
                .width       (16),
                .tc_mode     (0),
                .num_cyc     (SQRT_CYC),
                .rst_mode    (1),
                .input_mode  (0),
                .output_mode (1),
                .early_start (0)
            ) u_sqrt (
                .clk      (clk),
                .rst_n    (rst_n),
                .hold     (1'b0),
                .start    (start),
                .a        (a[16 * g +: 16]),
                .complete (),
                .root     (root)
            );
            assign sqrt_16[16 * g +: 16] = {8'd0, root};
        end
        // Two 32-bit square roots (16-bit root each)
        for (g = 0; g < 2; g = g + 1) begin : sqrt_32_g
            wire [15:0] root;
            DW_sqrt_seq #(
                .width       (32),
                .tc_mode     (0),
                .num_cyc     (SQRT_CYC),
                .rst_mode    (1),
                .input_mode  (0),
                .output_mode (1),
                .early_start (0)
            ) u_sqrt (
                .clk      (clk),
                .rst_n    (rst_n),
                .hold     (1'b0),
                .start    (start),
                .a        (a[32 * g +: 32]),
                .complete (),
                .root     (root)
            );
            assign sqrt_32[32 * g +: 32] = {16'd0, root};
        end
    endgenerate

    // One 64-bit square root (32-bit root)
    wire [31:0] root_64;

    DW_sqrt_seq #(
        .width       (64),
        .tc_mode     (0),
        .num_cyc     (SQRT_CYC),
        .rst_mode    (1),
        .input_mode  (0),
        .output_mode (1),
        .early_start (0)
    ) u_sqrt_64 (
        .clk      (clk),
        .rst_n    (rst_n),
        .hold     (1'b0),
        .start    (start),
        .a        (a),
        .complete (),
        .root     (root_64)
    );

    assign sqrt_64 = {32'd0, root_64};

    reg [0:63] sqrt_result;   // roots for the current ww

    always @(*) begin
        sqrt_result = 64'd0;
        case (ww)
            2'b00: begin
                sqrt_result = sqrt_8;
            end
            2'b01: begin
                sqrt_result = sqrt_16;
            end
            2'b10: begin
                sqrt_result = sqrt_32;
            end
            2'b11: begin
                sqrt_result = sqrt_64;
            end
        endcase
    end

    // ---------------------------------------------------------------
    // Result select
    // ---------------------------------------------------------------
    always @(*) begin
        result = 64'd0;
        case (func)
            6'b001000: begin    // VMULEU
                result = mul_result;
            end
            6'b001001: begin    // VMULOU
                result = mul_result;
            end
            6'b001110: begin    // VDIV
                result = div_result;
            end
            6'b001111: begin    // VMOD
                result = mod_result;
            end
            6'b010000: begin    // VSQEU
                result = mul_result;
            end
            6'b010001: begin    // VSQOU
                result = mul_result;
            end
            6'b010010: begin    // VSQRT
                result = sqrt_result;
            end
            default: begin
                result = 64'd0;
            end
        endcase
    end

endmodule
