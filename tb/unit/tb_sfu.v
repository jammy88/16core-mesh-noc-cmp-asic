// Unit test of the sfu with sequential DesignWare units.
// Every func and ww gets directed edge cases, mixed edge-case pairs and uniform random pairs.
// The inputs are driven like the CPU does: start = 1 in the first cycle, inputs held for 8 cycles
// (10 for VDIV and VMOD), result checked in the last cycle. Between operations start = 0 and the
// inputs are random.
// Two references: a golden model written with Verilog operators in this file, and the old
// combinational sfu (sfu_comb_ref.v, copy of the Phase 3 module).
// Plusarg +VERBOSE prints every check, otherwise only failures and a few passes per case.
`timescale 1ns/10ps

module tb_sfu;

    parameter RANDOM_PAIRS = 2000;    // uniform random pairs per func and ww
    parameter EDGE_PAIRS   = 500;     // mixed edge-case pairs per func and ww

    reg         clk;
    reg         reset;
    reg         start;
    reg  [0:63] a;
    reg  [0:63] b;
    reg  [0:5]  func;
    reg  [0:1]  ww;
    wire [0:63] result;
    wire [0:63] ref_result;

    sfu dut (
        .clk    (clk),
        .reset  (reset),
        .start  (start),
        .a      (a),
        .b      (b),
        .func   (func),
        .ww     (ww),
        .result (result)
    );

    sfu_comb_ref u_ref (
        .a      (a),
        .b      (b),
        .func   (func),
        .ww     (ww),
        .result (ref_result)
    );

    initial begin
        clk = 1'b0;
    end

    always begin
        #5 clk = ~clk;
    end

    // ---------------------------------------------------------------
    // Golden model
    // ---------------------------------------------------------------
    // Unsigned value of subfield idx (0 = most significant) of width w
    function [63:0] field;
        input [63:0] value;
        input integer w;
        input integer idx;
        begin
            field = (value << (w * idx)) >> (64 - w);
        end
    endfunction

    function [63:0] isqrt64;
        input [63:0] x;
        reg [63:0] rem_v;
        reg [63:0] res_v;
        reg [63:0] bit_v;
        begin
            rem_v = x;
            res_v = 64'd0;
            bit_v = 64'd1 << 62;
            while (bit_v > rem_v) begin
                bit_v = bit_v >> 2;
            end
            while (bit_v != 64'd0) begin
                if (rem_v >= res_v + bit_v) begin
                    rem_v = rem_v - (res_v + bit_v);
                    res_v = (res_v >> 1) + bit_v;
                end else begin
                    res_v = res_v >> 1;
                end
                bit_v = bit_v >> 2;
            end
            isqrt64 = res_v;
        end
    endfunction

    function [0:63] golden;
        input [0:63] ga;
        input [0:63] gb;
        input [0:5]  gfunc;
        input [0:1]  gww;
        integer     w;
        integer     n;
        integer     k;
        integer     odd;
        reg         sq;
        reg [63:0]  sa;
        reg [63:0]  sb;
        reg [63:0]  x;
        reg [63:0]  y;
        reg [63:0]  v;
        reg [63:0]  r;
        reg [63:0]  fmask;
        begin
            sa = ga;
            sb = gb;
            r = 64'd0;
            case (gww)
                2'b00: begin
                    w = 8;
                end
                2'b01: begin
                    w = 16;
                end
                2'b10: begin
                    w = 32;
                end
                default: begin
                    w = 64;
                end
            endcase
            n = 64 / w;
            if (w == 64) begin
                fmask = {64{1'b1}};
            end else begin
                fmask = (64'd1 << w) - 64'd1;
            end
            case (gfunc)
                6'b001000, 6'b001001, 6'b010000, 6'b010001: begin    // multiply and square
                    odd = (gfunc == 6'b001001 || gfunc == 6'b010001) ? 1 : 0;
                    sq = (gfunc == 6'b010000 || gfunc == 6'b010001);
                    if (w != 64) begin
                        for (k = 0; k < n / 2; k = k + 1) begin
                            x = field(sa, w, 2 * k + odd);
                            if (sq) begin
                                y = x;
                            end else begin
                                y = field(sb, w, 2 * k + odd);
                            end
                            v = x * y;
                            r = r | (v << (64 - 2 * w * (k + 1)));
                        end
                    end
                end
                6'b001110: begin    // VDIV
                    for (k = 0; k < n; k = k + 1) begin
                        x = field(sa, w, k);
                        y = field(sb, w, k);
                        if (y == 64'd0) begin
                            v = fmask;
                        end else begin
                            v = x / y;
                        end
                        r = r | (v << (64 - w * (k + 1)));
                    end
                end
                6'b001111: begin    // VMOD
                    for (k = 0; k < n; k = k + 1) begin
                        x = field(sa, w, k);
                        y = field(sb, w, k);
                        if (y == 64'd0) begin
                            v = x;
                        end else begin
                            v = x % y;
                        end
                        r = r | (v << (64 - w * (k + 1)));
                    end
                end
                6'b010010: begin    // VSQRT
                    for (k = 0; k < n; k = k + 1) begin
                        x = field(sa, w, k);
                        v = isqrt64(x);
                        r = r | (v << (64 - w * (k + 1)));
                    end
                end
                default: begin
                    r = 64'd0;
                end
            endcase
            golden = r;
        end
    endfunction

    // ---------------------------------------------------------------
    // Test bookkeeping
    // ---------------------------------------------------------------
    integer     seed;
    integer     verbose;
    integer     total_checks;
    integer     total_fails;
    integer     case_checks [0:27];    // index = func_index * 4 + ww
    integer     case_fails  [0:27];
    integer     case_index;
    integer     case_ops;              // operations done in the current case
    integer     ops_done;
    reg [0:63]  expected;
    reg [8*8-1:0] func_name;

    reg [0:5] func_list [0:6];

    initial begin
        func_list[0] = 6'b001000;    // VMULEU
        func_list[1] = 6'b001001;    // VMULOU
        func_list[2] = 6'b010000;    // VSQEU
        func_list[3] = 6'b010001;    // VSQOU
        func_list[4] = 6'b001110;    // VDIV
        func_list[5] = 6'b001111;    // VMOD
        func_list[6] = 6'b010010;    // VSQRT
    end

    function [8*8-1:0] name_of;
        input [0:5] f;
        begin
            case (f)
                6'b001000: begin
                    name_of = "VMULEU";
                end
                6'b001001: begin
                    name_of = "VMULOU";
                end
                6'b010000: begin
                    name_of = "VSQEU";
                end
                6'b010001: begin
                    name_of = "VSQOU";
                end
                6'b001110: begin
                    name_of = "VDIV";
                end
                6'b001111: begin
                    name_of = "VMOD";
                end
                6'b010010: begin
                    name_of = "VSQRT";
                end
                default: begin
                    name_of = "?";
                end
            endcase
        end
    endfunction

    // One operation: idle gap, then 8 cycles (10 for VDIV and VMOD) from the start cycle, check in the last cycle
    task run_op;
        input [0:63] op_a;
        input [0:63] op_b;
        input [0:5]  op_func;
        input [0:1]  op_ww;
        integer gap;
        integer j;
        integer lat;
        reg     ok_golden;
        reg     ok_ref;
        begin
            gap = {$random(seed)} % 4;
            for (j = 0; j < gap; j = j + 1) begin
                @(negedge clk);
                start = 1'b0;
                a    = {$random(seed), $random(seed)};
                b    = {$random(seed), $random(seed)};
                func = $random(seed);
                ww   = $random(seed);
            end
            lat = (op_func == 6'b001110 || op_func == 6'b001111) ? 10 : 8;
            @(negedge clk);
            start = 1'b1;
            a    = op_a;
            b    = op_b;
            func = op_func;
            ww   = op_ww;
            @(posedge clk);
            #1 start = 1'b0;
            repeat (lat - 2) begin
                @(posedge clk);
            end
            @(negedge clk);
            expected  = golden(op_a, op_b, op_func, op_ww);
            ok_golden = (result === expected);
            ok_ref    = (result === ref_result);
            total_checks = total_checks + 1;
            case_checks[case_index] = case_checks[case_index] + 1;
            if (!(ok_golden && ok_ref)) begin
                total_fails = total_fails + 1;
                case_fails[case_index] = case_fails[case_index] + 1;
            end
            if (!(ok_golden && ok_ref)) begin
                $display("FAIL %0s ww=%0d a=%h b=%h got=%h golden=%h old_sfu=%h (t=%0t)",
                         name_of(op_func), op_ww, op_a, op_b, result, expected, ref_result, $time);
            end else if (verbose != 0 || case_ops < 2) begin
                $display("PASS %0s ww=%0d a=%h b=%h result=%h", name_of(op_func), op_ww, op_a, op_b, result);
            end
            case_ops = case_ops + 1;
            ops_done = ops_done + 1;
            if (ops_done == 300) begin
                $dumpoff;
            end
        end
    endtask

    // ---------------------------------------------------------------
    // Operand generators
    // ---------------------------------------------------------------
    reg [0:63] directed [0:11];

    initial begin
        directed[0]  = 64'h0000000000000000;
        directed[1]  = 64'hFFFFFFFFFFFFFFFF;
        directed[2]  = 64'h0101010101010101;
        directed[3]  = 64'h0001000100010001;
        directed[4]  = 64'h0000000100000001;
        directed[5]  = 64'h0000000000000001;
        directed[6]  = 64'h8080808080808080;
        directed[7]  = 64'h8000800080008000;
        directed[8]  = 64'h8000000080000000;
        directed[9]  = 64'h8000000000000000;
        directed[10] = 64'h7F7F7F7F7F7F7F7F;
        directed[11] = 64'hFFFEFFFEFFFEFFFE;
    end

    reg [0:63] edge_a;
    reg [0:63] edge_b;

    // Build a pair whose subfields (width w) are picked from edge cases
    task make_edge_pair;
        input integer w;
        integer k;
        integer cls;
        reg [63:0] fm;
        reg [63:0] ea;
        reg [63:0] eb;
        reg [63:0] va;
        reg [63:0] vb;
        begin
            ea = 64'd0;
            eb = 64'd0;
            if (w == 64) begin
                fm = {64{1'b1}};
            end else begin
                fm = (64'd1 << w) - 64'd1;
            end
            for (k = 0; k < 64 / w; k = k + 1) begin
                va = {$random(seed), $random(seed)} & fm;
                vb = {$random(seed), $random(seed)} & fm;
                cls = {$random(seed)} % 12;
                case (cls)
                    0: begin
                        vb = 64'd0;                    // divide by zero
                    end
                    1: begin
                        va = 64'd0;
                    end
                    2: begin
                        va = 64'd1;
                        vb = 64'd1;
                    end
                    3: begin
                        va = fm;                       // maximum
                        vb = fm;
                    end
                    4: begin
                        va = fm;
                        vb = 64'd1;
                    end
                    5: begin
                        vb = va;                       // a == b
                    end
                    6: begin
                        vb = (va + 64'd1) & fm;        // a < b by one (or wraps to 0)
                    end
                    7: begin
                        va = (vb > 64'd0) ? ((vb - 64'd1) & fm) : 64'd0;    // a just below b
                    end
                    8: begin
                        va = fm - 64'd1;
                        vb = fm;
                    end
                    9: begin
                        va = 64'd1 << (w - 1);         // sign-bit pattern
                    end
                    10: begin
                        vb = {$random(seed)} % 4;      // small divisor
                    end
                    default: begin
                        // fully random
                    end
                endcase
                ea = ea | (va << (64 - w * (k + 1)));
                eb = eb | (vb << (64 - w * (k + 1)));
            end
            edge_a = ea;
            edge_b = eb;
        end
    endtask

    // ---------------------------------------------------------------
    // Main
    // ---------------------------------------------------------------
    integer fi;
    integer wi;
    integer p;
    integer q;
    integer wbits;
    integer pairs_total;

    initial begin
        seed = 32'h5F3A_1C27;
        verbose = $test$plusargs("VERBOSE");
        total_checks = 0;
        total_fails = 0;
        ops_done = 0;
        for (p = 0; p < 28; p = p + 1) begin
            case_checks[p] = 0;
            case_fails[p] = 0;
        end
        $dumpfile("tb_sfu.vcd");
        $dumpvars(1, tb_sfu);
        reset = 1'b1;
        start = 1'b0;
        a = 64'd0;
        b = 64'd0;
        func = 6'd0;
        ww = 2'd0;
        repeat (3) begin
            @(negedge clk);
        end
        reset = 1'b0;
        @(negedge clk);

        for (fi = 0; fi < 7; fi = fi + 1) begin
            for (wi = 0; wi < 4; wi = wi + 1) begin
                case_index = fi * 4 + wi;
                case_ops = 0;
                wbits = 8 << wi;
                // Directed: every pair of the edge patterns
                for (p = 0; p < 12; p = p + 1) begin
                    for (q = 0; q < 12; q = q + 1) begin
                        run_op(directed[p], directed[q], func_list[fi], wi);
                    end
                end
                // Mixed edge cases per subfield
                for (p = 0; p < EDGE_PAIRS; p = p + 1) begin
                    make_edge_pair(wbits);
                    run_op(edge_a, edge_b, func_list[fi], wi);
                end
                // Uniform random
                for (p = 0; p < RANDOM_PAIRS; p = p + 1) begin
                    run_op({$random(seed), $random(seed)}, {$random(seed), $random(seed)}, func_list[fi], wi);
                end
                $display("CASE %0s ww=%0d: %0d checks, %0d failures", name_of(func_list[fi]), wi,
                         case_checks[case_index], case_fails[case_index]);
            end
        end

        // Reset in the middle of an operation, then the unit must work again
        case_index = 0;
        case_ops = 0;
        @(negedge clk);
        start = 1'b1;
        a = 64'hDEADBEEFCAFEF00D;
        b = 64'h0123456789ABCDEF;
        func = 6'b001110;
        ww = 2'b11;
        @(posedge clk);
        #1 start = 1'b0;
        repeat (3) begin
            @(posedge clk);
        end
        @(negedge clk);
        reset = 1'b1;
        @(negedge clk);
        reset = 1'b0;
        start = 1'b0;
        for (p = 0; p < 20; p = p + 1) begin
            run_op({$random(seed), $random(seed)}, {$random(seed), $random(seed)}, func_list[p % 7], p % 4);
        end

        $display("");
        $display("Summary: %0d checks, %0d failures (%0d operations)", total_checks, total_fails, ops_done);
        if (total_fails == 0) begin
            $display("UNIT TEST PASSED");
        end else begin
            $display("UNIT TEST FAILED");
        end
        $finish;
    end

endmodule
