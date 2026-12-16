`timescale 1ns/1ps

// 64-bit packet buffer with a full flag (one per VC at each port).
// Sync active-high reset clears full and data_out.

module buffer (
    input clk,
    input reset,                // sync, active-high
    input wr_en,                // load wr_data, set full
    input [63:0] wr_data,
    input clr,                  // packet consumed, clear full
    output reg [63:0] data_out, // valid only when full == 1
    output reg full
);

    // Control: full flag (wr_en has priority over clr)
    always @(posedge clk) begin
        if (reset)
            full <= 1'b0;
        else if (wr_en)
            full <= 1'b1;
        else if (clr)
            full <= 1'b0;
    end

    // Datapath: load-enable register, cleared by reset (no x in gate-level simulation)
    always @(posedge clk) begin
        if (reset) begin
            data_out <= 64'd0;
        end
        else if (wr_en) begin
            data_out <= wr_data;
        end
    end

endmodule