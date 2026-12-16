////////////////////////////////////////////////////////////////////////////
// Register file (EE577B Project Phase 2)
//
//   * 32 registers x 64 bits; 2 asynchronous read ports and 1 synchronous
//     write port with write enable (wrEn).
//   * Synchronous active-high reset clears every register.
//   * Register 0 is hard-wired to zero and read-only.
//   * Each byte of the write data has its own enable (PPP write-back).
////////////////////////////////////////////////////////////////////////////
// Writes to r0 are ignored and r0 always reads as zero.
// Each byte of the write data has its own enable (PPP write-back).
// No internal bypass: a read in the same cycle as a write returns the old value.
module register_file (
    input         clk,
    input         reset,
    input         wrEn,       // write enable
    input  [0:4]  wrAddr,     // write address
    input  [0:63] wrData,     // write data
    input  [0:7]  wrByteEn,   // byte k write enable (bits [8k:8k+7])
    input  [0:4]  rdAddr0,    // read port 0 address
    output [0:63] rdData0,    // read port 0 data
    input  [0:4]  rdAddr1,    // read port 1 address
    output [0:63] rdData1     // read port 1 data
);

    reg [0:63] regfile [0:31]; // r0 - r31

    integer i;   // register index for reset
    integer k;   // byte index for byte-enable writes

    // Synchronous reset and byte-enable write
    always @(posedge clk) begin
        if (reset) begin
            for (i = 0; i < 32; i = i + 1) begin
                regfile[i] <= 64'd0;
            end
        end else begin
            if (wrEn && (wrAddr != 5'd0)) begin
                for (k = 0; k < 8; k = k + 1) begin
                    if (wrByteEn[k]) begin
                        regfile[wrAddr][8*k +: 8] <= wrData[8*k +: 8];
                    end
                end
            end
        end
    end

    // Asynchronous reads; r0 always reads as zero
    assign rdData0 = (rdAddr0 == 5'd0) ? 64'd0 : regfile[rdAddr0];
    assign rdData1 = (rdAddr1 == 5'd0) ? 64'd0 : regfile[rdAddr1];

endmodule
