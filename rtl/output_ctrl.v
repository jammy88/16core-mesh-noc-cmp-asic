`timescale 1ns/1ps

// Output controller: one arbiter and one buffer per VC.
// polarity 0: write even, send odd.  polarity 1: write odd, send even.
// so is Mealy: it depends on ro in the same cycle.

module output_ctrl (
    input clk,
    input reset,      // sync, active-high
    input polarity,   // 0 = even cycle, 1 = odd cycle

    // Internal side (from input controllers)
    input [4:0]   req,        // req[i]: input i wants this output
    input [63:0]  pkt_N2S,    // packet from the N2S input controller
    input [63:0]  pkt_S2N,
    input [63:0]  pkt_E2W,
    input [63:0]  pkt_W2E,
    input [63:0]  pkt_PE,
    output [4:0]   gnt,        // one-hot grant back to the inputs

    // External link (to downstream router or NIC)
    input ro,          // downstream ready for the VC sent this cycle
    output so,         // send: packet on dout is valid
    output [63:0]  dout
);

    parameter INIT_PTR = 0;    // arbiter priority after reset

    wire        full_even, full_odd;
    wire [63:0] data_even, data_odd;
    wire [4:0]  gnt_even, gnt_odd;

    // Arbitration only for the VC written internally, and only if its buffer is empty
    wire en_even = ~polarity & ~full_even;
    wire en_odd  =  polarity & ~full_odd;

    rr_arbiter #(.INIT_PTR(INIT_PTR)) u_arb_even (
        .clk   (clk),
        .reset (reset),
        .en    (en_even),
        .req   (req),
        .gnt   (gnt_even)
    );

    rr_arbiter #(.INIT_PTR(INIT_PTR)) u_arb_odd (
        .clk   (clk),
        .reset (reset),
        .en    (en_odd),
        .req   (req),
        .gnt   (gnt_odd)
    );

    // Only one arbiter is enabled per cycle
    assign gnt = gnt_even | gnt_odd;

    // Winner's packet (AND-OR mux, gnt is one-hot)
    wire [63:0] pkt_sel = (pkt_N2S & {64{gnt[0]}})
                        | (pkt_S2N & {64{gnt[1]}})
                        | (pkt_E2W & {64{gnt[2]}})
                        | (pkt_W2E & {64{gnt[3]}})
                        | (pkt_PE  & {64{gnt[4]}});

    // Link side: polarity 1 sends the even VC, polarity 0 sends the odd VC
    assign so   = ro & (polarity ? full_even : full_odd);
    assign dout = polarity ? data_even : data_odd;

    buffer u_buf_even (
        .clk      (clk),
        .reset    (reset),
        .wr_en    (|gnt_even),
        .wr_data  (pkt_sel),
        .clr      (so &  polarity),
        .data_out (data_even),
        .full     (full_even)
    );

    buffer u_buf_odd (
        .clk      (clk),
        .reset    (reset),
        .wr_en    (|gnt_odd),
        .wr_data  (pkt_sel),
        .clr      (so & ~polarity),
        .data_out (data_odd),
        .full     (full_odd)
    );

endmodule