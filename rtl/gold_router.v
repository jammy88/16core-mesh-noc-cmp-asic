`timescale 1ns/1ps

// 5-port router. Direction names follow the packet's travel direction.
// Vector index: N2S=0 S2N=1 E2W=2 W2E=3 PE=4.
// polarity: 0 during reset, then toggles every cycle.

module gold_router (
    input         clk,
    input         reset,      // sync, active-high
    output reg    polarity,   // 0 = even cycle, 1 = odd cycle
    input         N2S_si,
    output        N2S_ri,
    input  [63:0] N2S_di,
    input         S2N_si,
    output        S2N_ri,
    input  [63:0] S2N_di,
    input         E2W_si,
    output        E2W_ri,
    input  [63:0] E2W_di,
    input         W2E_si,
    output        W2E_ri,
    input  [63:0] W2E_di,
    input         PE_si,
    output        PE_ri,
    input  [63:0] PE_di,
    output        N2S_so,
    input         N2S_ro,
    output [63:0] N2S_do,
    output        S2N_so,
    input         S2N_ro,
    output [63:0] S2N_do,
    output        E2W_so,
    input         E2W_ro,
    output [63:0] E2W_do,
    output        W2E_so,
    input         W2E_ro,
    output [63:0] W2E_do,
    output        PE_so,
    input         PE_ro,
    output [63:0] PE_do
);

    parameter X = 0;          // this router's column (0..3)
    parameter Y = 0;          // this router's row    (0..3)

    // Polarity generator
    always @(posedge clk) begin
        if (reset) begin
            polarity <= 1'b0;
        end
        else begin
            polarity <= ~polarity;
        end
    end

    // Wires of the input controllers
    //   in_req_<D>: one-hot request, bit o = this input wants output o
    //   in_pkt_<D>: packet with the hop field rewritten, goes to every output controller
    //   in_gnt_<D>: 1 when any output granted this input
    wire [4:0]  in_req_N2S;
    wire [63:0] in_pkt_N2S;
    wire        in_gnt_N2S;
    wire [4:0]  in_req_S2N;
    wire [63:0] in_pkt_S2N;
    wire        in_gnt_S2N;
    wire [4:0]  in_req_E2W;
    wire [63:0] in_pkt_E2W;
    wire        in_gnt_E2W;
    wire [4:0]  in_req_W2E;
    wire [63:0] in_pkt_W2E;
    wire        in_gnt_W2E;
    wire [4:0]  in_req_PE;
    wire [63:0] in_pkt_PE;
    wire        in_gnt_PE;

    // Wires of the output controllers
    //   out_req_<D>: bit i = input i wants this output
    //   out_gnt_<D>: one-hot grant, bit i = this output granted input i
    wire [4:0]  out_req_N2S;
    wire [4:0]  out_gnt_N2S;
    wire [4:0]  out_req_S2N;
    wire [4:0]  out_gnt_S2N;
    wire [4:0]  out_req_E2W;
    wire [4:0]  out_gnt_E2W;
    wire [4:0]  out_req_W2E;
    wire [4:0]  out_gnt_W2E;
    wire [4:0]  out_req_PE;
    wire [4:0]  out_gnt_PE;

    // Collect the requests for each output (column o of the in_req table)
    assign out_req_N2S = {in_req_PE[0], in_req_W2E[0], in_req_E2W[0], in_req_S2N[0], in_req_N2S[0]};
    assign out_req_S2N = {in_req_PE[1], in_req_W2E[1], in_req_E2W[1], in_req_S2N[1], in_req_N2S[1]};
    assign out_req_E2W = {in_req_PE[2], in_req_W2E[2], in_req_E2W[2], in_req_S2N[2], in_req_N2S[2]};
    assign out_req_W2E = {in_req_PE[3], in_req_W2E[3], in_req_E2W[3], in_req_S2N[3], in_req_N2S[3]};
    assign out_req_PE  = {in_req_PE[4], in_req_W2E[4], in_req_E2W[4], in_req_S2N[4], in_req_N2S[4]};

    // Collect the grants for each input (bit i of every out_gnt)
    assign in_gnt_N2S = out_gnt_N2S[0] | out_gnt_S2N[0] | out_gnt_E2W[0] | out_gnt_W2E[0] | out_gnt_PE[0];
    assign in_gnt_S2N = out_gnt_N2S[1] | out_gnt_S2N[1] | out_gnt_E2W[1] | out_gnt_W2E[1] | out_gnt_PE[1];
    assign in_gnt_E2W = out_gnt_N2S[2] | out_gnt_S2N[2] | out_gnt_E2W[2] | out_gnt_W2E[2] | out_gnt_PE[2];
    assign in_gnt_W2E = out_gnt_N2S[3] | out_gnt_S2N[3] | out_gnt_E2W[3] | out_gnt_W2E[3] | out_gnt_PE[3];
    assign in_gnt_PE  = out_gnt_N2S[4] | out_gnt_S2N[4] | out_gnt_E2W[4] | out_gnt_W2E[4] | out_gnt_PE[4];

    // Input controllers
    input_ctrl #(.X(X), .Y(Y)) u_in_N2S (
        .clk      (clk),
        .reset    (reset),
        .polarity (polarity),
        .si       (N2S_si),
        .ri       (N2S_ri),
        .di       (N2S_di),
        .req      (in_req_N2S),
        .gnt      (in_gnt_N2S),
        .pkt_out  (in_pkt_N2S)
    );

    input_ctrl #(.X(X), .Y(Y)) u_in_S2N (
        .clk      (clk),
        .reset    (reset),
        .polarity (polarity),
        .si       (S2N_si),
        .ri       (S2N_ri),
        .di       (S2N_di),
        .req      (in_req_S2N),
        .gnt      (in_gnt_S2N),
        .pkt_out  (in_pkt_S2N)
    );

    input_ctrl #(.X(X), .Y(Y)) u_in_E2W (
        .clk      (clk),
        .reset    (reset),
        .polarity (polarity),
        .si       (E2W_si),
        .ri       (E2W_ri),
        .di       (E2W_di),
        .req      (in_req_E2W),
        .gnt      (in_gnt_E2W),
        .pkt_out  (in_pkt_E2W)
    );

    input_ctrl #(.X(X), .Y(Y)) u_in_W2E (
        .clk      (clk),
        .reset    (reset),
        .polarity (polarity),
        .si       (W2E_si),
        .ri       (W2E_ri),
        .di       (W2E_di),
        .req      (in_req_W2E),
        .gnt      (in_gnt_W2E),
        .pkt_out  (in_pkt_W2E)
    );

    input_ctrl #(.X(X), .Y(Y)) u_in_PE (
        .clk      (clk),
        .reset    (reset),
        .polarity (polarity),
        .si       (PE_si),
        .ri       (PE_ri),
        .di       (PE_di),
        .req      (in_req_PE),
        .gnt      (in_gnt_PE),
        .pkt_out  (in_pkt_PE)
    );

    // Output controllers
    output_ctrl #(.INIT_PTR(0)) u_out_N2S (
        .clk      (clk),
        .reset    (reset),
        .polarity (polarity),
        .req      (out_req_N2S),
        .pkt_N2S  (in_pkt_N2S),
        .pkt_S2N  (in_pkt_S2N),
        .pkt_E2W  (in_pkt_E2W),
        .pkt_W2E  (in_pkt_W2E),
        .pkt_PE   (in_pkt_PE),
        .gnt      (out_gnt_N2S),
        .ro       (N2S_ro),
        .so       (N2S_so),
        .dout     (N2S_do)
    );

    output_ctrl #(.INIT_PTR(1)) u_out_S2N (
        .clk      (clk),
        .reset    (reset),
        .polarity (polarity),
        .req      (out_req_S2N),
        .pkt_N2S  (in_pkt_N2S),
        .pkt_S2N  (in_pkt_S2N),
        .pkt_E2W  (in_pkt_E2W),
        .pkt_W2E  (in_pkt_W2E),
        .pkt_PE   (in_pkt_PE),
        .gnt      (out_gnt_S2N),
        .ro       (S2N_ro),
        .so       (S2N_so),
        .dout     (S2N_do)
    );

    output_ctrl #(.INIT_PTR(2)) u_out_E2W (
        .clk      (clk),
        .reset    (reset),
        .polarity (polarity),
        .req      (out_req_E2W),
        .pkt_N2S  (in_pkt_N2S),
        .pkt_S2N  (in_pkt_S2N),
        .pkt_E2W  (in_pkt_E2W),
        .pkt_W2E  (in_pkt_W2E),
        .pkt_PE   (in_pkt_PE),
        .gnt      (out_gnt_E2W),
        .ro       (E2W_ro),
        .so       (E2W_so),
        .dout     (E2W_do)
    );

    output_ctrl #(.INIT_PTR(3)) u_out_W2E (
        .clk      (clk),
        .reset    (reset),
        .polarity (polarity),
        .req      (out_req_W2E),
        .pkt_N2S  (in_pkt_N2S),
        .pkt_S2N  (in_pkt_S2N),
        .pkt_E2W  (in_pkt_E2W),
        .pkt_W2E  (in_pkt_W2E),
        .pkt_PE   (in_pkt_PE),
        .gnt      (out_gnt_W2E),
        .ro       (W2E_ro),
        .so       (W2E_so),
        .dout     (W2E_do)
    );

    output_ctrl #(.INIT_PTR(0)) u_out_PE (
        .clk      (clk),
        .reset    (reset),
        .polarity (polarity),
        .req      (out_req_PE),
        .pkt_N2S  (in_pkt_N2S),
        .pkt_S2N  (in_pkt_S2N),
        .pkt_E2W  (in_pkt_E2W),
        .pkt_W2E  (in_pkt_W2E),
        .pkt_PE   (in_pkt_PE),
        .gnt      (out_gnt_PE),
        .ro       (PE_ro),
        .so       (PE_so),
        .dout     (PE_do)
    );

endmodule