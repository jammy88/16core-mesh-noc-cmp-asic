`timescale 1ns/1ps

// Round-robin arbiter for one output VC, 5 requesters (mask based).
// After a grant, the mask moves to the inputs above the winner.

module rr_arbiter (
    input        clk,
    input        reset,     // sync, active-high
    input        en,        // grant allowed this cycle
    input  [4:0] req,       // bit i = input i requests this output
    output [4:0] gnt        // one-hot grant (combinational)
);

    parameter INIT_PTR = 0; // highest-priority input after reset

    reg  [4:0] mask;        // 1 = input at or after the pointer

    wire [4:0] req_hi  = req & mask;                 // requests at/after pointer
    wire [4:0] gnt_hi  = req_hi & (~req_hi + 5'd1);  // lowest set bit of req_hi
    wire [4:0] gnt_all = req    & (~req    + 5'd1);  // lowest set bit of req (wrap)
    wire [4:0] gnt_sel = (req_hi != 5'd0) ? gnt_hi : gnt_all;

    wire conflict = ((req & (req - 5'd1)) != 5'd0); // two or more requests

    assign gnt = en ? gnt_sel : 5'd0;

    // Priority update: only on a granted conflict
    always @(posedge clk) begin
        if (reset) begin
            mask <= 5'b11111 << INIT_PTR;
        end
        else if (en && conflict) begin
            mask <= ~(gnt | (gnt - 5'd1));           // inputs above the winner
        end
    end

endmodule