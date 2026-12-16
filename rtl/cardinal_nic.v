////////////////////////////////////////////////////////////////////////////
// Cardinal Network Interface Component (EE577B Phase 3)
//
// Module name and ports are fixed: the grading testbench connects by name.
//
// Registers, selected by addr[0:1]:
//   00  input buffer    read only, a read empties the buffer
//   01  input status    read only
//   10  output buffer   write only
//   11  output status   read only
// A status read returns its bit on d_out[63]. A store to a read-only register
// or to a full output buffer is ignored.
//
// Timing:
//   * Processor side: inputs are sampled at the rising edge. d_out is
//     registered (like the data memory) and is 0 after an edge that is not a load.
//   * Input channel: net_si = 1 at a rising edge latches net_di; net_ri = 1
//     while the buffer is empty.
//   * Output channel: a packet is taken at an edge where net_so = 1. At that
//     edge net_ro must be 1 and net_polarity must be ~vc (vc = bit 0). The
//     buffer is released only at such an edge, otherwise the packet is kept
//     and offered again.
//   * Reset: synchronous, active high. Buffers empty, status 0, net_so = 0,
//     net_ri = 1, d_out = 0.
//
// Bit order is [0:63]: bit 0 is the vc bit, bit 63 the status bit on d_out.
////////////////////////////////////////////////////////////////////////////
module cardinal_nic (
    input         clk,          // rising-edge clock
    input         reset,        // synchronous, active high
    // processor side
    input  [0:1]  addr,         // register select (map above)
    input  [0:63] d_in,         // packet from the processor
    output [0:63] d_out,        // register content to the processor
    input         nicEn,        // NIC enable
    input         nicWrEn,      // NIC write enable
    // router side, network input channel (router -> processor)
    input         net_si,       // router sends a packet
    output        net_ri,       // input channel buffer is empty
    input  [0:63] net_di,       // packet from the router
    // router side, network output channel (processor -> router)
    output        net_so,       // NIC sends a packet
    input         net_ro,       // router can accept a packet
    output [0:63] net_do,       // packet to the router
    input         net_polarity  // polarity of the connected router
);

    // net_so is combinational and includes net_ro: a blocked packet stays and is offered again

    // Register addresses
    localparam ADDR_IN_BUF     = 2'b00;
    localparam ADDR_IN_STATUS  = 2'b01;
    localparam ADDR_OUT_BUF    = 2'b10;
    localparam ADDR_OUT_STATUS = 2'b11;

    // Buffers and status registers (status = 1 when the buffer holds a packet)
    reg [0:63] in_buf;
    reg in_full;
    reg [0:63] out_buf;
    reg out_full;
    reg [0:63] d_out_reg;     // registered read data

    assign d_out = d_out_reg;

    // Processor operations
    wire load_en = nicEn & ~nicWrEn;
    wire store_en = nicEn &  nicWrEn;
    wire load_in_buf = load_en  & (addr == ADDR_IN_BUF);
    wire store_out_buf = store_en & (addr == ADDR_OUT_BUF) & ~out_full;   // store to a full buffer is ignored

    // Network input channel: ready while empty
    assign net_ri = ~in_full;
    wire in_write = net_si & ~in_full;        // a packet sent to a full buffer is ignored (protects the stored packet)

    // Network output channel: send when full, router ready and polarity == ~vc (vc = out_buf[0])
    //   polarity 0 sends VC1 packets, polarity 1 sends VC0 packets
    assign net_so = out_full & net_ro & (out_buf[0] ^ net_polarity);
    assign net_do = out_buf;

    // Status bit on the processor data bus: d_out[63], the LSB (the other 63 bits are 0)
    wire [0:63] in_status_word  = {63'd0, in_full};
    wire [0:63] out_status_word = {63'd0, out_full};

    always @(posedge clk) begin
        if (reset) begin
            in_buf    <= 64'd0;
            in_full   <= 1'b0;
            out_buf   <= 64'd0;
            out_full  <= 1'b0;
            d_out_reg <= 64'd0;
        end
        else begin
            // Network input channel
            if (in_write) begin
                in_buf  <= net_di;
                in_full <= 1'b1;
            end
            else if (load_in_buf) begin
                in_full <= 1'b0;                // reading empties the buffer
            end

            // Network output channel
            if (store_out_buf) begin
                out_buf  <= d_in;
                out_full <= 1'b1;
            end
            else if (net_so) begin
                out_full <= 1'b0;               // packet leaves the NIC
            end

            // Processor read data (registered)
            if (load_en) begin
                case (addr)
                    ADDR_IN_BUF:     d_out_reg <= in_buf;           // empty buffer: returns the old content
                    ADDR_IN_STATUS:  d_out_reg <= in_status_word;
                    ADDR_OUT_STATUS: d_out_reg <= out_status_word;
                    default:         d_out_reg <= 64'd0;            // output buffer is write only
                endcase
            end
            else begin
                d_out_reg <= 64'd0;
            end
        end
    end

endmodule
