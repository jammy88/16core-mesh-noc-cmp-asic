`timescale 1ns/1ps

// XY routing, combinational: X first, then Y, then PE.
// x grows east, y grows south.
// Hop field pkt[55:48] = {0, x hops left (unary), 0, y hops left (unary)}, counted after this router's move.
// All other bits pass through unchanged.

module route_xy (
    input      [63:0] pkt_in,
    output reg [4:0]  route,    // one-hot: [0]N2S [1]S2N [2]E2W [3]W2E [4]PE
    output reg [63:0] pkt_out   // pkt_in with the hop field rewritten
);

    parameter X = 0;           // this router's column (0..3)
    parameter Y = 0;           // this router's row    (0..3)

    // Output port index
    localparam N2S = 0, S2N = 1, E2W = 2, W2E = 3, PE = 4;

    // Destination fields of the header
    wire [1:0] dest_x = pkt_in[61:60];
    wire [1:0] dest_y = pkt_in[59:58];

    // Hops still to go when the packet is at this router, unary code:
    //   bit k = 1 when the distance is larger than k   (distance 0 -> 000, 1 -> 001, 2 -> 011, 3 -> 111)
    // X and Y are constants, so these are small comparisons of the 2-bit destination fields.
    wire [2:0] arrive_x;
    wire [2:0] arrive_y;

    assign arrive_x[0] = (dest_x != X);
    assign arrive_x[1] = (dest_x > X + 1) | (dest_x + 1 < X);
    assign arrive_x[2] = (dest_x > X + 2) | (dest_x + 2 < X);

    assign arrive_y[0] = (dest_y != Y);
    assign arrive_y[1] = (dest_y > Y + 1) | (dest_y + 1 < Y);
    assign arrive_y[2] = (dest_y > Y + 2) | (dest_y + 2 < Y);

    // Hops left after this router's move
    reg [2:0] hop_x;
    reg [2:0] hop_y;

    always @(*) begin
        // Default: no route (avoids latches)
        route = 5'b0;
        hop_x = arrive_x;
        hop_y = arrive_y;

        if (dest_x > X) begin              // destination is to the east
            route[W2E] = 1'b1;
            hop_x      = arrive_x >> 1;    // one x hop taken
        end
        else if (dest_x < X) begin         // destination is to the west
            route[E2W] = 1'b1;
            hop_x      = arrive_x >> 1;
        end
        else if (dest_y > Y) begin         // same column, destination is to the south
            route[N2S] = 1'b1;
            hop_y      = arrive_y >> 1;    // one y hop taken
        end
        else if (dest_y < Y) begin         // same column, destination is to the north
            route[S2N] = 1'b1;
            hop_y      = arrive_y >> 1;
        end
        else begin                         // arrived
            route[PE] = 1'b1;
        end

        // Rewrite the hop field [55:48] = {0, x hops, 0, y hops}; everything else is unchanged
        pkt_out        = pkt_in;
        pkt_out[55:48] = {1'b0, hop_x, 1'b0, hop_y};
    end

endmodule
