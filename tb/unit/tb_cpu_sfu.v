// Checks the EX stall of one cardinal_cpu while it runs a program (+PREFIX=<prefix>, node 0 files).
// The memories are the course models, the NIC is a stub (input status 1, output status 0,
// fixed packet). The program result is not compared here (make test does that); this bench
// checks properties of the stall in every cycle:
//   - an SFU instruction stays in EX for 8 cycles (10 for VDIV and VMOD), ex_sfu_cnt counts 0..7 (0..9)
//   - no memory or NIC enable is set while an SFU instruction is in EX
//   - during the stall PC, IF/ID and ID/EX hold, the forwarded operands are kept in ID/EX,
//     the SFU inputs do not change, and EX/WB receives bubbles
//   - the SFU inputs and the result are never x
`timescale 1ns/10ps

module tb_cpu_sfu;


    reg         clk;
    reg         reset;
    reg         done;
    wire [0:31] pc_out;
    wire [0:31] addr_out;
    wire        mem_en;
    wire        mem_wr_en;
    wire [0:63] d_out;
    wire [0:1]  addr_nic;
    wire [0:63] din_nic;
    wire        nic_en;
    wire        nic_wr_en;
    wire [0:63] dout_nic;
    wire [0:31] imem_data;
    wire [0:63] dmem_data;
    wire [0:31] inst_in;
    wire [0:63] d_in;

    cardinal_cpu dut (
        .clk      (clk),
        .reset    (reset),
        .inst_in  (inst_in),
        .d_in     (d_in),
        .pc_out   (pc_out),
        .addr_out (addr_out),
        .memEn    (mem_en),
        .memWrEn  (mem_wr_en),
        .d_out    (d_out),
        .addr_nic (addr_nic),
        .din_nic  (din_nic),
        .dout_nic (dout_nic),
        .nicEn    (nic_en),
        .nicWrEn  (nic_wr_en)
    );

    imem im (.memAddr(pc_out[22:29]), .dataOut(imem_data));
    dmem dm (.clk(clk), .memEn(mem_en), .memWrEn(mem_wr_en), .memAddr(addr_out[24:31]),
             .dataIn(d_out), .dataOut(dmem_data));

    assign #1 inst_in = done ? 32'd0 : imem_data;
    assign #1 d_in    = dmem_data;

    // NIC stub: the read data appears in the cycle after the access, like the real NIC
    reg [0:1]  nic_addr_q;
    reg        nic_en_q;
    reg [0:63] nic_data;
    always @(posedge clk) begin
        nic_addr_q <= addr_nic;
        nic_en_q   <= nic_en;
    end
    always @(*) begin
        case (nic_addr_q)
            2'b00: begin
                nic_data = 64'hA401000500000506;    // input buffer
            end
            2'b01: begin
                nic_data = 64'd1;                   // input status: packet available
            end
            default: begin
                nic_data = 64'd0;                   // output buffer, output status: empty
            end
        endcase
    end
    assign #1 dout_nic = nic_data;

    initial begin
        clk = 1'b0;
    end

    always begin
        #5 clk = ~clk;
    end

    // ---------------------------------------------------------------
    // Load program and run
    // ---------------------------------------------------------------
    reg [8*200-1:0] prefix;
    reg [8*220-1:0] imem_name;
    reg [8*220-1:0] dmem_name;
    integer         k;
    integer         cycle;
    integer         done_cycle;

    initial begin
        if (!$value$plusargs("PREFIX=%s", prefix)) begin
            prefix = "tests/sfu_hazard";
        end
        for (k = 0; k < 256; k = k + 1) begin
            im.MEM[k] = 32'd0;
            dm.MEM[k] = 64'd0;
        end
        $sformat(imem_name, "%0s.imem.0.fill", prefix);
        $sformat(dmem_name, "%0s.dmem.0.fill", prefix);
        $readmemh(imem_name, im.MEM);
        $readmemh(dmem_name, dm.MEM);
        done       = 1'b0;
        done_cycle = 0;
        cycle      = 0;
        reset      = 1'b1;
        repeat (5) begin
            @(negedge clk);
        end
        reset = 1'b0;
    end

    always @(negedge clk) begin
        if (!reset) begin
            cycle = cycle + 1;
            if (!done && imem_data === 32'd0) begin
                done       = 1'b1;
                done_cycle = cycle;
            end
        end
    end

    // ---------------------------------------------------------------
    // Monitor, sampled in the middle of every cycle
    // ---------------------------------------------------------------
    integer errors;
    integer checks;
    integer sfu_instructions;
    integer stall_cycles;
    integer first_cycle_forwarded;       // SFU operand forwarded from WB in the first EX cycle
    integer first_cycle_forwarded_nic;   // the same, with NIC load data

    reg         prev_valid;
    reg         prev_stall;
    reg         prev_is_sfu;
    reg [0:3]   prev_cnt;
    reg [0:31]  prev_pc;
    reg [0:31]  prev_if_id_inst;
    reg [0:63]  prev_ex_op_a;
    reg [0:63]  prev_ex_op_b;
    reg [0:63]  prev_sfu_a;
    reg [0:63]  prev_sfu_b;
    reg [0:5]   prev_func;
    reg [0:1]   prev_ww;
    reg [0:4]   prev_rd;
    reg [0:4]   prev_src_a;
    reg [0:4]   prev_src_b;
    reg [0:15]  prev_imm;
    reg [0:7]   prev_byte_en;
    reg [0:3]   expected_cnt;

    task fail;
        input [8*60-1:0] what;
        begin
            errors = errors + 1;
            $display("FAIL cycle %0d pc %0h: %0s", cycle, dut.pc, what);
        end
    endtask

    initial begin
        errors = 0;
        checks = 0;
        sfu_instructions = 0;
        stall_cycles = 0;
        first_cycle_forwarded = 0;
        first_cycle_forwarded_nic = 0;
        prev_valid = 1'b0;
        prev_stall = 1'b0;
        prev_is_sfu = 1'b0;
        prev_cnt = 4'd0;
    end

    always @(negedge clk) begin
        if (!reset && cycle > 1) begin
            // Enables must be off while an SFU instruction is in EX
            if (dut.ex_is_sfu) begin
                checks = checks + 1;
                if (mem_en !== 1'b0 || mem_wr_en !== 1'b0 || nic_en !== 1'b0 || nic_wr_en !== 1'b0) begin
                    fail("memory or NIC enable set while an SFU instruction is in EX");
                end
                checks = checks + 1;
                if ((^dut.u_sfu.a) === 1'bx || (^dut.u_sfu.b) === 1'bx) begin
                    fail("SFU operand is x");
                end
            end
            // Counter sequence
            if (dut.ex_is_sfu) begin
                expected_cnt = (prev_is_sfu && prev_stall) ? (prev_cnt + 4'd1) : 4'd0;
            end else begin
                expected_cnt = 4'd0;
            end
            checks = checks + 1;
            if (dut.ex_sfu_cnt !== expected_cnt) begin
                fail("ex_sfu_cnt sequence");
            end
            if (dut.ex_is_sfu && dut.ex_sfu_cnt == 4'd0) begin
                sfu_instructions = sfu_instructions + 1;
                if (dut.ex_fwdA || dut.ex_fwdB) begin
                    first_cycle_forwarded = first_cycle_forwarded + 1;
                    if (dut.ex_wb_isLoad && dut.ex_wb_isNic) begin
                        first_cycle_forwarded_nic = first_cycle_forwarded_nic + 1;
                    end
                end
            end
            if (dut.ex_is_sfu && !dut.ex_stall) begin
                checks = checks + 1;
                if (dut.ex_sfu_cnt !== dut.ex_last_cnt) begin
                    fail("SFU instruction left EX after the wrong number of cycles");
                end
                checks = checks + 1;
                if ((^dut.sfu_result) === 1'bx) begin
                    fail("SFU result is x in the last cycle");
                end
            end
            if (dut.ex_stall) begin
                stall_cycles = stall_cycles + 1;
            end
            // Instruction address: the ID instruction while EX waits, pc otherwise
            checks = checks + 1;
            if (dut.ex_stall) begin
                if (pc_out !== dut.pc - 32'd4) begin
                    fail("pc_out is not pc - 4 during the stall");
                end
            end else begin
                if (pc_out !== dut.pc) begin
                    fail("pc_out is not pc");
                end
            end
            // Cycles that continue a stall: everything holds
            if (prev_valid && prev_stall) begin
                checks = checks + 1;
                if (dut.pc !== prev_pc || dut.if_id_inst !== prev_if_id_inst) begin
                    fail("PC or IF/ID changed during the stall");
                end
                checks = checks + 1;
                if (dut.id_ex_func !== prev_func || dut.id_ex_ww !== prev_ww || dut.id_ex_rd !== prev_rd ||
                    dut.id_ex_srcA !== prev_src_a || dut.id_ex_srcB !== prev_src_b || dut.id_ex_imm !== prev_imm ||
                    dut.id_ex_byteEn !== prev_byte_en) begin
                    fail("ID/EX control fields changed during the stall");
                end
                checks = checks + 1;
                if (dut.id_ex_opA !== prev_ex_op_a || dut.id_ex_opB !== prev_ex_op_b) begin
                    fail("forwarded operands not kept in ID/EX");
                end
                checks = checks + 1;
                if (dut.u_sfu.a !== prev_sfu_a || dut.u_sfu.b !== prev_sfu_b) begin
                    fail("SFU inputs changed during the stall");
                end
                checks = checks + 1;
                if (dut.ex_wb_regWrEn !== 1'b0 || dut.ex_wb_isLoad !== 1'b0 || dut.ex_wb_byteEn !== 8'd0 ||
                    dut.ex_wb_rd !== 5'd0 || dut.ex_wb_result !== 64'd0) begin
                    fail("EX/WB is not a bubble during the stall");
                end
            end
            prev_valid      = 1'b1;
            prev_stall      = dut.ex_stall;
            prev_is_sfu     = dut.ex_is_sfu;
            prev_cnt        = dut.ex_sfu_cnt;
            prev_pc         = dut.pc;
            prev_if_id_inst = dut.if_id_inst;
            prev_ex_op_a    = dut.ex_opA;
            prev_ex_op_b    = dut.ex_opB;
            prev_sfu_a      = dut.u_sfu.a;
            prev_sfu_b      = dut.u_sfu.b;
            prev_func       = dut.id_ex_func;
            prev_ww         = dut.id_ex_ww;
            prev_rd         = dut.id_ex_rd;
            prev_src_a      = dut.id_ex_srcA;
            prev_src_b      = dut.id_ex_srcB;
            prev_imm        = dut.id_ex_imm;
            prev_byte_en    = dut.id_ex_byteEn;
        end
    end

    initial begin
        wait (done == 1'b1);
        repeat (60) begin
            @(negedge clk);
        end
        $display("");
        $display("Program %0s: end word fetched in cycle %0d", prefix, done_cycle);
        $display("SFU instructions %0d, stall cycles %0d (7 per mul/sqrt, 9 per div/mod instruction), first-cycle forwarded operands %0d (NIC load data: %0d)",
                 sfu_instructions, stall_cycles, first_cycle_forwarded, first_cycle_forwarded_nic);
        $display("%0d checks, %0d failures", checks, errors);
        if (errors == 0 && sfu_instructions > 0) begin
            $display("CPU STALL TEST PASSED");
        end else begin
            $display("CPU STALL TEST FAILED");
        end
        $finish;
    end

    initial begin
        #2000000;
        $display("CPU STALL TEST FAILED: timeout");
        $finish;
    end

endmodule
