`timescale 1ns/1ps

// Input controller: one buffer per VC.
// polarity 0: external link -> odd, internal -> even.  polarity 1: swapped.
// The internal VC packet is routed and requests an output port.

module input_ctrl (
    input clk,
    input reset,      // sync, active-high
    input polarity,   // 0 = even cycle, 1 = odd cycle

    // External link (from upstream router or NIC)
    input        si,  // upstream sends a packet this cycle
    output       ri,  // ready: external-VC buffer is empty
    input [63:0] di,  // packet from upstream

    // Internal side (to output controllers)
    output [4:0]  req,      // one-hot output request of internal-VC packet
    input         gnt,      // request granted: packet leaves this cycle
    output [63:0] pkt_out   // internal-VC packet (hop field rewritten by route_xy)
);

    parameter X = 0;          // this router's column (0..3)
    parameter Y = 0;          // this router's row    (0..3)

    wire        full_even, full_odd;
    wire [63:0] data_even, data_odd;

    // External write: polarity 1 -> even buffer, polarity 0 -> odd buffer
    wire wr_en_even = si &  polarity;
    wire wr_en_odd  = si & ~polarity;

    // Internal read: polarity 0 -> even buffer, polarity 1 -> odd buffer
    wire clr_even   = gnt & ~polarity;
    wire clr_odd    = gnt &  polarity;

    // Ready for the VC the external link writes this cycle
    assign ri = polarity ? ~full_even : ~full_odd;

    // Packet of the VC handled internally this cycle
    wire        int_full = polarity ? full_odd : full_even;
    wire [63:0] int_data = polarity ? data_odd : data_even;
    wire [4:0]  route;

    buffer u_buf_even (
        .clk      (clk),
        .reset    (reset),
        .wr_en    (wr_en_even),
        .wr_data  (di),
        .clr      (clr_even),
        .data_out (data_even),
        .full     (full_even)
    );

    buffer u_buf_odd (
        .clk      (clk),
        .reset    (reset),
        .wr_en    (wr_en_odd),
        .wr_data  (di),
        .clr      (clr_odd),
        .data_out (data_odd),
        .full     (full_odd)
    );

    route_xy #(.X(X), .Y(Y)) u_route (
        .pkt_in  (int_data),
        .route   (route),
        .pkt_out (pkt_out)
    );

    // Request only when the internal-VC buffer holds a packet
    assign req = int_full ? route : 5'b00000;

endmodule