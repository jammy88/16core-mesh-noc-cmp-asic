`timescale 1ns/1ps

// 4x4 mesh of gold_router. Node N = 4*y + x, (0,0) is the upper-left corner, x grows east, y grows south.
// Port names follow the TA rules (node<N>_pesi ...). Edge ports that leave the mesh are tied off.
// Internal wires: <dir>_<signal>_x<X>y<Y>.

module gold_mesh_4x4 #(parameter PACKET_SIZE = 64) (
    input                      clk,
    input                      reset,
    input                      node0_pesi,
    output                     node0_peri,
    input  [PACKET_SIZE-1:0]   node0_pedi,
    output                     node0_peso,
    input                      node0_pero,
    output [PACKET_SIZE-1:0]   node0_pedo,
    output                     node0_polarity,
    input                      node1_pesi,
    output                     node1_peri,
    input  [PACKET_SIZE-1:0]   node1_pedi,
    output                     node1_peso,
    input                      node1_pero,
    output [PACKET_SIZE-1:0]   node1_pedo,
    output                     node1_polarity,
    input                      node2_pesi,
    output                     node2_peri,
    input  [PACKET_SIZE-1:0]   node2_pedi,
    output                     node2_peso,
    input                      node2_pero,
    output [PACKET_SIZE-1:0]   node2_pedo,
    output                     node2_polarity,
    input                      node3_pesi,
    output                     node3_peri,
    input  [PACKET_SIZE-1:0]   node3_pedi,
    output                     node3_peso,
    input                      node3_pero,
    output [PACKET_SIZE-1:0]   node3_pedo,
    output                     node3_polarity,
    input                      node4_pesi,
    output                     node4_peri,
    input  [PACKET_SIZE-1:0]   node4_pedi,
    output                     node4_peso,
    input                      node4_pero,
    output [PACKET_SIZE-1:0]   node4_pedo,
    output                     node4_polarity,
    input                      node5_pesi,
    output                     node5_peri,
    input  [PACKET_SIZE-1:0]   node5_pedi,
    output                     node5_peso,
    input                      node5_pero,
    output [PACKET_SIZE-1:0]   node5_pedo,
    output                     node5_polarity,
    input                      node6_pesi,
    output                     node6_peri,
    input  [PACKET_SIZE-1:0]   node6_pedi,
    output                     node6_peso,
    input                      node6_pero,
    output [PACKET_SIZE-1:0]   node6_pedo,
    output                     node6_polarity,
    input                      node7_pesi,
    output                     node7_peri,
    input  [PACKET_SIZE-1:0]   node7_pedi,
    output                     node7_peso,
    input                      node7_pero,
    output [PACKET_SIZE-1:0]   node7_pedo,
    output                     node7_polarity,
    input                      node8_pesi,
    output                     node8_peri,
    input  [PACKET_SIZE-1:0]   node8_pedi,
    output                     node8_peso,
    input                      node8_pero,
    output [PACKET_SIZE-1:0]   node8_pedo,
    output                     node8_polarity,
    input                      node9_pesi,
    output                     node9_peri,
    input  [PACKET_SIZE-1:0]   node9_pedi,
    output                     node9_peso,
    input                      node9_pero,
    output [PACKET_SIZE-1:0]   node9_pedo,
    output                     node9_polarity,
    input                      node10_pesi,
    output                     node10_peri,
    input  [PACKET_SIZE-1:0]   node10_pedi,
    output                     node10_peso,
    input                      node10_pero,
    output [PACKET_SIZE-1:0]   node10_pedo,
    output                     node10_polarity,
    input                      node11_pesi,
    output                     node11_peri,
    input  [PACKET_SIZE-1:0]   node11_pedi,
    output                     node11_peso,
    input                      node11_pero,
    output [PACKET_SIZE-1:0]   node11_pedo,
    output                     node11_polarity,
    input                      node12_pesi,
    output                     node12_peri,
    input  [PACKET_SIZE-1:0]   node12_pedi,
    output                     node12_peso,
    input                      node12_pero,
    output [PACKET_SIZE-1:0]   node12_pedo,
    output                     node12_polarity,
    input                      node13_pesi,
    output                     node13_peri,
    input  [PACKET_SIZE-1:0]   node13_pedi,
    output                     node13_peso,
    input                      node13_pero,
    output [PACKET_SIZE-1:0]   node13_pedo,
    output                     node13_polarity,
    input                      node14_pesi,
    output                     node14_peri,
    input  [PACKET_SIZE-1:0]   node14_pedi,
    output                     node14_peso,
    input                      node14_pero,
    output [PACKET_SIZE-1:0]   node14_pedo,
    output                     node14_polarity,
    input                      node15_pesi,
    output                     node15_peri,
    input  [PACKET_SIZE-1:0]   node15_pedi,
    output                     node15_peso,
    input                      node15_pero,
    output [PACKET_SIZE-1:0]   node15_pedo,
    output                     node15_polarity
);

    // Router output signals (one set per router and direction)
    wire        n2s_so_x0y0, n2s_ri_x0y0;
    wire [63:0] n2s_do_x0y0;
    wire        s2n_so_x0y0, s2n_ri_x0y0;
    wire [63:0] s2n_do_x0y0;
    wire        e2w_so_x0y0, e2w_ri_x0y0;
    wire [63:0] e2w_do_x0y0;
    wire        w2e_so_x0y0, w2e_ri_x0y0;
    wire [63:0] w2e_do_x0y0;
    wire        n2s_so_x1y0, n2s_ri_x1y0;
    wire [63:0] n2s_do_x1y0;
    wire        s2n_so_x1y0, s2n_ri_x1y0;
    wire [63:0] s2n_do_x1y0;
    wire        e2w_so_x1y0, e2w_ri_x1y0;
    wire [63:0] e2w_do_x1y0;
    wire        w2e_so_x1y0, w2e_ri_x1y0;
    wire [63:0] w2e_do_x1y0;
    wire        n2s_so_x2y0, n2s_ri_x2y0;
    wire [63:0] n2s_do_x2y0;
    wire        s2n_so_x2y0, s2n_ri_x2y0;
    wire [63:0] s2n_do_x2y0;
    wire        e2w_so_x2y0, e2w_ri_x2y0;
    wire [63:0] e2w_do_x2y0;
    wire        w2e_so_x2y0, w2e_ri_x2y0;
    wire [63:0] w2e_do_x2y0;
    wire        n2s_so_x3y0, n2s_ri_x3y0;
    wire [63:0] n2s_do_x3y0;
    wire        s2n_so_x3y0, s2n_ri_x3y0;
    wire [63:0] s2n_do_x3y0;
    wire        e2w_so_x3y0, e2w_ri_x3y0;
    wire [63:0] e2w_do_x3y0;
    wire        w2e_so_x3y0, w2e_ri_x3y0;
    wire [63:0] w2e_do_x3y0;
    wire        n2s_so_x0y1, n2s_ri_x0y1;
    wire [63:0] n2s_do_x0y1;
    wire        s2n_so_x0y1, s2n_ri_x0y1;
    wire [63:0] s2n_do_x0y1;
    wire        e2w_so_x0y1, e2w_ri_x0y1;
    wire [63:0] e2w_do_x0y1;
    wire        w2e_so_x0y1, w2e_ri_x0y1;
    wire [63:0] w2e_do_x0y1;
    wire        n2s_so_x1y1, n2s_ri_x1y1;
    wire [63:0] n2s_do_x1y1;
    wire        s2n_so_x1y1, s2n_ri_x1y1;
    wire [63:0] s2n_do_x1y1;
    wire        e2w_so_x1y1, e2w_ri_x1y1;
    wire [63:0] e2w_do_x1y1;
    wire        w2e_so_x1y1, w2e_ri_x1y1;
    wire [63:0] w2e_do_x1y1;
    wire        n2s_so_x2y1, n2s_ri_x2y1;
    wire [63:0] n2s_do_x2y1;
    wire        s2n_so_x2y1, s2n_ri_x2y1;
    wire [63:0] s2n_do_x2y1;
    wire        e2w_so_x2y1, e2w_ri_x2y1;
    wire [63:0] e2w_do_x2y1;
    wire        w2e_so_x2y1, w2e_ri_x2y1;
    wire [63:0] w2e_do_x2y1;
    wire        n2s_so_x3y1, n2s_ri_x3y1;
    wire [63:0] n2s_do_x3y1;
    wire        s2n_so_x3y1, s2n_ri_x3y1;
    wire [63:0] s2n_do_x3y1;
    wire        e2w_so_x3y1, e2w_ri_x3y1;
    wire [63:0] e2w_do_x3y1;
    wire        w2e_so_x3y1, w2e_ri_x3y1;
    wire [63:0] w2e_do_x3y1;
    wire        n2s_so_x0y2, n2s_ri_x0y2;
    wire [63:0] n2s_do_x0y2;
    wire        s2n_so_x0y2, s2n_ri_x0y2;
    wire [63:0] s2n_do_x0y2;
    wire        e2w_so_x0y2, e2w_ri_x0y2;
    wire [63:0] e2w_do_x0y2;
    wire        w2e_so_x0y2, w2e_ri_x0y2;
    wire [63:0] w2e_do_x0y2;
    wire        n2s_so_x1y2, n2s_ri_x1y2;
    wire [63:0] n2s_do_x1y2;
    wire        s2n_so_x1y2, s2n_ri_x1y2;
    wire [63:0] s2n_do_x1y2;
    wire        e2w_so_x1y2, e2w_ri_x1y2;
    wire [63:0] e2w_do_x1y2;
    wire        w2e_so_x1y2, w2e_ri_x1y2;
    wire [63:0] w2e_do_x1y2;
    wire        n2s_so_x2y2, n2s_ri_x2y2;
    wire [63:0] n2s_do_x2y2;
    wire        s2n_so_x2y2, s2n_ri_x2y2;
    wire [63:0] s2n_do_x2y2;
    wire        e2w_so_x2y2, e2w_ri_x2y2;
    wire [63:0] e2w_do_x2y2;
    wire        w2e_so_x2y2, w2e_ri_x2y2;
    wire [63:0] w2e_do_x2y2;
    wire        n2s_so_x3y2, n2s_ri_x3y2;
    wire [63:0] n2s_do_x3y2;
    wire        s2n_so_x3y2, s2n_ri_x3y2;
    wire [63:0] s2n_do_x3y2;
    wire        e2w_so_x3y2, e2w_ri_x3y2;
    wire [63:0] e2w_do_x3y2;
    wire        w2e_so_x3y2, w2e_ri_x3y2;
    wire [63:0] w2e_do_x3y2;
    wire        n2s_so_x0y3, n2s_ri_x0y3;
    wire [63:0] n2s_do_x0y3;
    wire        s2n_so_x0y3, s2n_ri_x0y3;
    wire [63:0] s2n_do_x0y3;
    wire        e2w_so_x0y3, e2w_ri_x0y3;
    wire [63:0] e2w_do_x0y3;
    wire        w2e_so_x0y3, w2e_ri_x0y3;
    wire [63:0] w2e_do_x0y3;
    wire        n2s_so_x1y3, n2s_ri_x1y3;
    wire [63:0] n2s_do_x1y3;
    wire        s2n_so_x1y3, s2n_ri_x1y3;
    wire [63:0] s2n_do_x1y3;
    wire        e2w_so_x1y3, e2w_ri_x1y3;
    wire [63:0] e2w_do_x1y3;
    wire        w2e_so_x1y3, w2e_ri_x1y3;
    wire [63:0] w2e_do_x1y3;
    wire        n2s_so_x2y3, n2s_ri_x2y3;
    wire [63:0] n2s_do_x2y3;
    wire        s2n_so_x2y3, s2n_ri_x2y3;
    wire [63:0] s2n_do_x2y3;
    wire        e2w_so_x2y3, e2w_ri_x2y3;
    wire [63:0] e2w_do_x2y3;
    wire        w2e_so_x2y3, w2e_ri_x2y3;
    wire [63:0] w2e_do_x2y3;
    wire        n2s_so_x3y3, n2s_ri_x3y3;
    wire [63:0] n2s_do_x3y3;
    wire        s2n_so_x3y3, s2n_ri_x3y3;
    wire [63:0] s2n_do_x3y3;
    wire        e2w_so_x3y3, e2w_ri_x3y3;
    wire [63:0] e2w_do_x3y3;
    wire        w2e_so_x3y3, w2e_ri_x3y3;
    wire [63:0] w2e_do_x3y3;

    // ---- router (x=0, y=0) = node 0 ----
    gold_router #(.X(0), .Y(0)) r_x0y0 (
        .clk      (clk),
        .reset    (reset),
        .polarity (node0_polarity),
        .N2S_si (1'b0),
        .N2S_ri (n2s_ri_x0y0),
        .N2S_di (64'd0),
        .N2S_so (n2s_so_x0y0),
        .N2S_ro (n2s_ri_x0y1),
        .N2S_do (n2s_do_x0y0),
        .S2N_si (s2n_so_x0y1),
        .S2N_ri (s2n_ri_x0y0),
        .S2N_di (s2n_do_x0y1),
        .S2N_so (s2n_so_x0y0),
        .S2N_ro (1'b0),
        .S2N_do (s2n_do_x0y0),
        .E2W_si (e2w_so_x1y0),
        .E2W_ri (e2w_ri_x0y0),
        .E2W_di (e2w_do_x1y0),
        .E2W_so (e2w_so_x0y0),
        .E2W_ro (1'b0),
        .E2W_do (e2w_do_x0y0),
        .W2E_si (1'b0),
        .W2E_ri (w2e_ri_x0y0),
        .W2E_di (64'd0),
        .W2E_so (w2e_so_x0y0),
        .W2E_ro (w2e_ri_x1y0),
        .W2E_do (w2e_do_x0y0),
        .PE_si (node0_pesi),
        .PE_ri (node0_peri),
        .PE_di (node0_pedi),
        .PE_so (node0_peso),
        .PE_ro (node0_pero),
        .PE_do (node0_pedo)
    );

    // ---- router (x=1, y=0) = node 1 ----
    gold_router #(.X(1), .Y(0)) r_x1y0 (
        .clk      (clk),
        .reset    (reset),
        .polarity (node1_polarity),
        .N2S_si (1'b0),
        .N2S_ri (n2s_ri_x1y0),
        .N2S_di (64'd0),
        .N2S_so (n2s_so_x1y0),
        .N2S_ro (n2s_ri_x1y1),
        .N2S_do (n2s_do_x1y0),
        .S2N_si (s2n_so_x1y1),
        .S2N_ri (s2n_ri_x1y0),
        .S2N_di (s2n_do_x1y1),
        .S2N_so (s2n_so_x1y0),
        .S2N_ro (1'b0),
        .S2N_do (s2n_do_x1y0),
        .E2W_si (e2w_so_x2y0),
        .E2W_ri (e2w_ri_x1y0),
        .E2W_di (e2w_do_x2y0),
        .E2W_so (e2w_so_x1y0),
        .E2W_ro (e2w_ri_x0y0),
        .E2W_do (e2w_do_x1y0),
        .W2E_si (w2e_so_x0y0),
        .W2E_ri (w2e_ri_x1y0),
        .W2E_di (w2e_do_x0y0),
        .W2E_so (w2e_so_x1y0),
        .W2E_ro (w2e_ri_x2y0),
        .W2E_do (w2e_do_x1y0),
        .PE_si (node1_pesi),
        .PE_ri (node1_peri),
        .PE_di (node1_pedi),
        .PE_so (node1_peso),
        .PE_ro (node1_pero),
        .PE_do (node1_pedo)
    );

    // ---- router (x=2, y=0) = node 2 ----
    gold_router #(.X(2), .Y(0)) r_x2y0 (
        .clk      (clk),
        .reset    (reset),
        .polarity (node2_polarity),
        .N2S_si (1'b0),
        .N2S_ri (n2s_ri_x2y0),
        .N2S_di (64'd0),
        .N2S_so (n2s_so_x2y0),
        .N2S_ro (n2s_ri_x2y1),
        .N2S_do (n2s_do_x2y0),
        .S2N_si (s2n_so_x2y1),
        .S2N_ri (s2n_ri_x2y0),
        .S2N_di (s2n_do_x2y1),
        .S2N_so (s2n_so_x2y0),
        .S2N_ro (1'b0),
        .S2N_do (s2n_do_x2y0),
        .E2W_si (e2w_so_x3y0),
        .E2W_ri (e2w_ri_x2y0),
        .E2W_di (e2w_do_x3y0),
        .E2W_so (e2w_so_x2y0),
        .E2W_ro (e2w_ri_x1y0),
        .E2W_do (e2w_do_x2y0),
        .W2E_si (w2e_so_x1y0),
        .W2E_ri (w2e_ri_x2y0),
        .W2E_di (w2e_do_x1y0),
        .W2E_so (w2e_so_x2y0),
        .W2E_ro (w2e_ri_x3y0),
        .W2E_do (w2e_do_x2y0),
        .PE_si (node2_pesi),
        .PE_ri (node2_peri),
        .PE_di (node2_pedi),
        .PE_so (node2_peso),
        .PE_ro (node2_pero),
        .PE_do (node2_pedo)
    );

    // ---- router (x=3, y=0) = node 3 ----
    gold_router #(.X(3), .Y(0)) r_x3y0 (
        .clk      (clk),
        .reset    (reset),
        .polarity (node3_polarity),
        .N2S_si (1'b0),
        .N2S_ri (n2s_ri_x3y0),
        .N2S_di (64'd0),
        .N2S_so (n2s_so_x3y0),
        .N2S_ro (n2s_ri_x3y1),
        .N2S_do (n2s_do_x3y0),
        .S2N_si (s2n_so_x3y1),
        .S2N_ri (s2n_ri_x3y0),
        .S2N_di (s2n_do_x3y1),
        .S2N_so (s2n_so_x3y0),
        .S2N_ro (1'b0),
        .S2N_do (s2n_do_x3y0),
        .E2W_si (1'b0),
        .E2W_ri (e2w_ri_x3y0),
        .E2W_di (64'd0),
        .E2W_so (e2w_so_x3y0),
        .E2W_ro (e2w_ri_x2y0),
        .E2W_do (e2w_do_x3y0),
        .W2E_si (w2e_so_x2y0),
        .W2E_ri (w2e_ri_x3y0),
        .W2E_di (w2e_do_x2y0),
        .W2E_so (w2e_so_x3y0),
        .W2E_ro (1'b0),
        .W2E_do (w2e_do_x3y0),
        .PE_si (node3_pesi),
        .PE_ri (node3_peri),
        .PE_di (node3_pedi),
        .PE_so (node3_peso),
        .PE_ro (node3_pero),
        .PE_do (node3_pedo)
    );

    // ---- router (x=0, y=1) = node 4 ----
    gold_router #(.X(0), .Y(1)) r_x0y1 (
        .clk      (clk),
        .reset    (reset),
        .polarity (node4_polarity),
        .N2S_si (n2s_so_x0y0),
        .N2S_ri (n2s_ri_x0y1),
        .N2S_di (n2s_do_x0y0),
        .N2S_so (n2s_so_x0y1),
        .N2S_ro (n2s_ri_x0y2),
        .N2S_do (n2s_do_x0y1),
        .S2N_si (s2n_so_x0y2),
        .S2N_ri (s2n_ri_x0y1),
        .S2N_di (s2n_do_x0y2),
        .S2N_so (s2n_so_x0y1),
        .S2N_ro (s2n_ri_x0y0),
        .S2N_do (s2n_do_x0y1),
        .E2W_si (e2w_so_x1y1),
        .E2W_ri (e2w_ri_x0y1),
        .E2W_di (e2w_do_x1y1),
        .E2W_so (e2w_so_x0y1),
        .E2W_ro (1'b0),
        .E2W_do (e2w_do_x0y1),
        .W2E_si (1'b0),
        .W2E_ri (w2e_ri_x0y1),
        .W2E_di (64'd0),
        .W2E_so (w2e_so_x0y1),
        .W2E_ro (w2e_ri_x1y1),
        .W2E_do (w2e_do_x0y1),
        .PE_si (node4_pesi),
        .PE_ri (node4_peri),
        .PE_di (node4_pedi),
        .PE_so (node4_peso),
        .PE_ro (node4_pero),
        .PE_do (node4_pedo)
    );

    // ---- router (x=1, y=1) = node 5 ----
    gold_router #(.X(1), .Y(1)) r_x1y1 (
        .clk      (clk),
        .reset    (reset),
        .polarity (node5_polarity),
        .N2S_si (n2s_so_x1y0),
        .N2S_ri (n2s_ri_x1y1),
        .N2S_di (n2s_do_x1y0),
        .N2S_so (n2s_so_x1y1),
        .N2S_ro (n2s_ri_x1y2),
        .N2S_do (n2s_do_x1y1),
        .S2N_si (s2n_so_x1y2),
        .S2N_ri (s2n_ri_x1y1),
        .S2N_di (s2n_do_x1y2),
        .S2N_so (s2n_so_x1y1),
        .S2N_ro (s2n_ri_x1y0),
        .S2N_do (s2n_do_x1y1),
        .E2W_si (e2w_so_x2y1),
        .E2W_ri (e2w_ri_x1y1),
        .E2W_di (e2w_do_x2y1),
        .E2W_so (e2w_so_x1y1),
        .E2W_ro (e2w_ri_x0y1),
        .E2W_do (e2w_do_x1y1),
        .W2E_si (w2e_so_x0y1),
        .W2E_ri (w2e_ri_x1y1),
        .W2E_di (w2e_do_x0y1),
        .W2E_so (w2e_so_x1y1),
        .W2E_ro (w2e_ri_x2y1),
        .W2E_do (w2e_do_x1y1),
        .PE_si (node5_pesi),
        .PE_ri (node5_peri),
        .PE_di (node5_pedi),
        .PE_so (node5_peso),
        .PE_ro (node5_pero),
        .PE_do (node5_pedo)
    );

    // ---- router (x=2, y=1) = node 6 ----
    gold_router #(.X(2), .Y(1)) r_x2y1 (
        .clk      (clk),
        .reset    (reset),
        .polarity (node6_polarity),
        .N2S_si (n2s_so_x2y0),
        .N2S_ri (n2s_ri_x2y1),
        .N2S_di (n2s_do_x2y0),
        .N2S_so (n2s_so_x2y1),
        .N2S_ro (n2s_ri_x2y2),
        .N2S_do (n2s_do_x2y1),
        .S2N_si (s2n_so_x2y2),
        .S2N_ri (s2n_ri_x2y1),
        .S2N_di (s2n_do_x2y2),
        .S2N_so (s2n_so_x2y1),
        .S2N_ro (s2n_ri_x2y0),
        .S2N_do (s2n_do_x2y1),
        .E2W_si (e2w_so_x3y1),
        .E2W_ri (e2w_ri_x2y1),
        .E2W_di (e2w_do_x3y1),
        .E2W_so (e2w_so_x2y1),
        .E2W_ro (e2w_ri_x1y1),
        .E2W_do (e2w_do_x2y1),
        .W2E_si (w2e_so_x1y1),
        .W2E_ri (w2e_ri_x2y1),
        .W2E_di (w2e_do_x1y1),
        .W2E_so (w2e_so_x2y1),
        .W2E_ro (w2e_ri_x3y1),
        .W2E_do (w2e_do_x2y1),
        .PE_si (node6_pesi),
        .PE_ri (node6_peri),
        .PE_di (node6_pedi),
        .PE_so (node6_peso),
        .PE_ro (node6_pero),
        .PE_do (node6_pedo)
    );

    // ---- router (x=3, y=1) = node 7 ----
    gold_router #(.X(3), .Y(1)) r_x3y1 (
        .clk      (clk),
        .reset    (reset),
        .polarity (node7_polarity),
        .N2S_si (n2s_so_x3y0),
        .N2S_ri (n2s_ri_x3y1),
        .N2S_di (n2s_do_x3y0),
        .N2S_so (n2s_so_x3y1),
        .N2S_ro (n2s_ri_x3y2),
        .N2S_do (n2s_do_x3y1),
        .S2N_si (s2n_so_x3y2),
        .S2N_ri (s2n_ri_x3y1),
        .S2N_di (s2n_do_x3y2),
        .S2N_so (s2n_so_x3y1),
        .S2N_ro (s2n_ri_x3y0),
        .S2N_do (s2n_do_x3y1),
        .E2W_si (1'b0),
        .E2W_ri (e2w_ri_x3y1),
        .E2W_di (64'd0),
        .E2W_so (e2w_so_x3y1),
        .E2W_ro (e2w_ri_x2y1),
        .E2W_do (e2w_do_x3y1),
        .W2E_si (w2e_so_x2y1),
        .W2E_ri (w2e_ri_x3y1),
        .W2E_di (w2e_do_x2y1),
        .W2E_so (w2e_so_x3y1),
        .W2E_ro (1'b0),
        .W2E_do (w2e_do_x3y1),
        .PE_si (node7_pesi),
        .PE_ri (node7_peri),
        .PE_di (node7_pedi),
        .PE_so (node7_peso),
        .PE_ro (node7_pero),
        .PE_do (node7_pedo)
    );

    // ---- router (x=0, y=2) = node 8 ----
    gold_router #(.X(0), .Y(2)) r_x0y2 (
        .clk      (clk),
        .reset    (reset),
        .polarity (node8_polarity),
        .N2S_si (n2s_so_x0y1),
        .N2S_ri (n2s_ri_x0y2),
        .N2S_di (n2s_do_x0y1),
        .N2S_so (n2s_so_x0y2),
        .N2S_ro (n2s_ri_x0y3),
        .N2S_do (n2s_do_x0y2),
        .S2N_si (s2n_so_x0y3),
        .S2N_ri (s2n_ri_x0y2),
        .S2N_di (s2n_do_x0y3),
        .S2N_so (s2n_so_x0y2),
        .S2N_ro (s2n_ri_x0y1),
        .S2N_do (s2n_do_x0y2),
        .E2W_si (e2w_so_x1y2),
        .E2W_ri (e2w_ri_x0y2),
        .E2W_di (e2w_do_x1y2),
        .E2W_so (e2w_so_x0y2),
        .E2W_ro (1'b0),
        .E2W_do (e2w_do_x0y2),
        .W2E_si (1'b0),
        .W2E_ri (w2e_ri_x0y2),
        .W2E_di (64'd0),
        .W2E_so (w2e_so_x0y2),
        .W2E_ro (w2e_ri_x1y2),
        .W2E_do (w2e_do_x0y2),
        .PE_si (node8_pesi),
        .PE_ri (node8_peri),
        .PE_di (node8_pedi),
        .PE_so (node8_peso),
        .PE_ro (node8_pero),
        .PE_do (node8_pedo)
    );

    // ---- router (x=1, y=2) = node 9 ----
    gold_router #(.X(1), .Y(2)) r_x1y2 (
        .clk      (clk),
        .reset    (reset),
        .polarity (node9_polarity),
        .N2S_si (n2s_so_x1y1),
        .N2S_ri (n2s_ri_x1y2),
        .N2S_di (n2s_do_x1y1),
        .N2S_so (n2s_so_x1y2),
        .N2S_ro (n2s_ri_x1y3),
        .N2S_do (n2s_do_x1y2),
        .S2N_si (s2n_so_x1y3),
        .S2N_ri (s2n_ri_x1y2),
        .S2N_di (s2n_do_x1y3),
        .S2N_so (s2n_so_x1y2),
        .S2N_ro (s2n_ri_x1y1),
        .S2N_do (s2n_do_x1y2),
        .E2W_si (e2w_so_x2y2),
        .E2W_ri (e2w_ri_x1y2),
        .E2W_di (e2w_do_x2y2),
        .E2W_so (e2w_so_x1y2),
        .E2W_ro (e2w_ri_x0y2),
        .E2W_do (e2w_do_x1y2),
        .W2E_si (w2e_so_x0y2),
        .W2E_ri (w2e_ri_x1y2),
        .W2E_di (w2e_do_x0y2),
        .W2E_so (w2e_so_x1y2),
        .W2E_ro (w2e_ri_x2y2),
        .W2E_do (w2e_do_x1y2),
        .PE_si (node9_pesi),
        .PE_ri (node9_peri),
        .PE_di (node9_pedi),
        .PE_so (node9_peso),
        .PE_ro (node9_pero),
        .PE_do (node9_pedo)
    );

    // ---- router (x=2, y=2) = node 10 ----
    gold_router #(.X(2), .Y(2)) r_x2y2 (
        .clk      (clk),
        .reset    (reset),
        .polarity (node10_polarity),
        .N2S_si (n2s_so_x2y1),
        .N2S_ri (n2s_ri_x2y2),
        .N2S_di (n2s_do_x2y1),
        .N2S_so (n2s_so_x2y2),
        .N2S_ro (n2s_ri_x2y3),
        .N2S_do (n2s_do_x2y2),
        .S2N_si (s2n_so_x2y3),
        .S2N_ri (s2n_ri_x2y2),
        .S2N_di (s2n_do_x2y3),
        .S2N_so (s2n_so_x2y2),
        .S2N_ro (s2n_ri_x2y1),
        .S2N_do (s2n_do_x2y2),
        .E2W_si (e2w_so_x3y2),
        .E2W_ri (e2w_ri_x2y2),
        .E2W_di (e2w_do_x3y2),
        .E2W_so (e2w_so_x2y2),
        .E2W_ro (e2w_ri_x1y2),
        .E2W_do (e2w_do_x2y2),
        .W2E_si (w2e_so_x1y2),
        .W2E_ri (w2e_ri_x2y2),
        .W2E_di (w2e_do_x1y2),
        .W2E_so (w2e_so_x2y2),
        .W2E_ro (w2e_ri_x3y2),
        .W2E_do (w2e_do_x2y2),
        .PE_si (node10_pesi),
        .PE_ri (node10_peri),
        .PE_di (node10_pedi),
        .PE_so (node10_peso),
        .PE_ro (node10_pero),
        .PE_do (node10_pedo)
    );

    // ---- router (x=3, y=2) = node 11 ----
    gold_router #(.X(3), .Y(2)) r_x3y2 (
        .clk      (clk),
        .reset    (reset),
        .polarity (node11_polarity),
        .N2S_si (n2s_so_x3y1),
        .N2S_ri (n2s_ri_x3y2),
        .N2S_di (n2s_do_x3y1),
        .N2S_so (n2s_so_x3y2),
        .N2S_ro (n2s_ri_x3y3),
        .N2S_do (n2s_do_x3y2),
        .S2N_si (s2n_so_x3y3),
        .S2N_ri (s2n_ri_x3y2),
        .S2N_di (s2n_do_x3y3),
        .S2N_so (s2n_so_x3y2),
        .S2N_ro (s2n_ri_x3y1),
        .S2N_do (s2n_do_x3y2),
        .E2W_si (1'b0),
        .E2W_ri (e2w_ri_x3y2),
        .E2W_di (64'd0),
        .E2W_so (e2w_so_x3y2),
        .E2W_ro (e2w_ri_x2y2),
        .E2W_do (e2w_do_x3y2),
        .W2E_si (w2e_so_x2y2),
        .W2E_ri (w2e_ri_x3y2),
        .W2E_di (w2e_do_x2y2),
        .W2E_so (w2e_so_x3y2),
        .W2E_ro (1'b0),
        .W2E_do (w2e_do_x3y2),
        .PE_si (node11_pesi),
        .PE_ri (node11_peri),
        .PE_di (node11_pedi),
        .PE_so (node11_peso),
        .PE_ro (node11_pero),
        .PE_do (node11_pedo)
    );

    // ---- router (x=0, y=3) = node 12 ----
    gold_router #(.X(0), .Y(3)) r_x0y3 (
        .clk      (clk),
        .reset    (reset),
        .polarity (node12_polarity),
        .N2S_si (n2s_so_x0y2),
        .N2S_ri (n2s_ri_x0y3),
        .N2S_di (n2s_do_x0y2),
        .N2S_so (n2s_so_x0y3),
        .N2S_ro (1'b0),
        .N2S_do (n2s_do_x0y3),
        .S2N_si (1'b0),
        .S2N_ri (s2n_ri_x0y3),
        .S2N_di (64'd0),
        .S2N_so (s2n_so_x0y3),
        .S2N_ro (s2n_ri_x0y2),
        .S2N_do (s2n_do_x0y3),
        .E2W_si (e2w_so_x1y3),
        .E2W_ri (e2w_ri_x0y3),
        .E2W_di (e2w_do_x1y3),
        .E2W_so (e2w_so_x0y3),
        .E2W_ro (1'b0),
        .E2W_do (e2w_do_x0y3),
        .W2E_si (1'b0),
        .W2E_ri (w2e_ri_x0y3),
        .W2E_di (64'd0),
        .W2E_so (w2e_so_x0y3),
        .W2E_ro (w2e_ri_x1y3),
        .W2E_do (w2e_do_x0y3),
        .PE_si (node12_pesi),
        .PE_ri (node12_peri),
        .PE_di (node12_pedi),
        .PE_so (node12_peso),
        .PE_ro (node12_pero),
        .PE_do (node12_pedo)
    );

    // ---- router (x=1, y=3) = node 13 ----
    gold_router #(.X(1), .Y(3)) r_x1y3 (
        .clk      (clk),
        .reset    (reset),
        .polarity (node13_polarity),
        .N2S_si (n2s_so_x1y2),
        .N2S_ri (n2s_ri_x1y3),
        .N2S_di (n2s_do_x1y2),
        .N2S_so (n2s_so_x1y3),
        .N2S_ro (1'b0),
        .N2S_do (n2s_do_x1y3),
        .S2N_si (1'b0),
        .S2N_ri (s2n_ri_x1y3),
        .S2N_di (64'd0),
        .S2N_so (s2n_so_x1y3),
        .S2N_ro (s2n_ri_x1y2),
        .S2N_do (s2n_do_x1y3),
        .E2W_si (e2w_so_x2y3),
        .E2W_ri (e2w_ri_x1y3),
        .E2W_di (e2w_do_x2y3),
        .E2W_so (e2w_so_x1y3),
        .E2W_ro (e2w_ri_x0y3),
        .E2W_do (e2w_do_x1y3),
        .W2E_si (w2e_so_x0y3),
        .W2E_ri (w2e_ri_x1y3),
        .W2E_di (w2e_do_x0y3),
        .W2E_so (w2e_so_x1y3),
        .W2E_ro (w2e_ri_x2y3),
        .W2E_do (w2e_do_x1y3),
        .PE_si (node13_pesi),
        .PE_ri (node13_peri),
        .PE_di (node13_pedi),
        .PE_so (node13_peso),
        .PE_ro (node13_pero),
        .PE_do (node13_pedo)
    );

    // ---- router (x=2, y=3) = node 14 ----
    gold_router #(.X(2), .Y(3)) r_x2y3 (
        .clk      (clk),
        .reset    (reset),
        .polarity (node14_polarity),
        .N2S_si (n2s_so_x2y2),
        .N2S_ri (n2s_ri_x2y3),
        .N2S_di (n2s_do_x2y2),
        .N2S_so (n2s_so_x2y3),
        .N2S_ro (1'b0),
        .N2S_do (n2s_do_x2y3),
        .S2N_si (1'b0),
        .S2N_ri (s2n_ri_x2y3),
        .S2N_di (64'd0),
        .S2N_so (s2n_so_x2y3),
        .S2N_ro (s2n_ri_x2y2),
        .S2N_do (s2n_do_x2y3),
        .E2W_si (e2w_so_x3y3),
        .E2W_ri (e2w_ri_x2y3),
        .E2W_di (e2w_do_x3y3),
        .E2W_so (e2w_so_x2y3),
        .E2W_ro (e2w_ri_x1y3),
        .E2W_do (e2w_do_x2y3),
        .W2E_si (w2e_so_x1y3),
        .W2E_ri (w2e_ri_x2y3),
        .W2E_di (w2e_do_x1y3),
        .W2E_so (w2e_so_x2y3),
        .W2E_ro (w2e_ri_x3y3),
        .W2E_do (w2e_do_x2y3),
        .PE_si (node14_pesi),
        .PE_ri (node14_peri),
        .PE_di (node14_pedi),
        .PE_so (node14_peso),
        .PE_ro (node14_pero),
        .PE_do (node14_pedo)
    );

    // ---- router (x=3, y=3) = node 15 ----
    gold_router #(.X(3), .Y(3)) r_x3y3 (
        .clk      (clk),
        .reset    (reset),
        .polarity (node15_polarity),
        .N2S_si (n2s_so_x3y2),
        .N2S_ri (n2s_ri_x3y3),
        .N2S_di (n2s_do_x3y2),
        .N2S_so (n2s_so_x3y3),
        .N2S_ro (1'b0),
        .N2S_do (n2s_do_x3y3),
        .S2N_si (1'b0),
        .S2N_ri (s2n_ri_x3y3),
        .S2N_di (64'd0),
        .S2N_so (s2n_so_x3y3),
        .S2N_ro (s2n_ri_x3y2),
        .S2N_do (s2n_do_x3y3),
        .E2W_si (1'b0),
        .E2W_ri (e2w_ri_x3y3),
        .E2W_di (64'd0),
        .E2W_so (e2w_so_x3y3),
        .E2W_ro (e2w_ri_x2y3),
        .E2W_do (e2w_do_x3y3),
        .W2E_si (w2e_so_x2y3),
        .W2E_ri (w2e_ri_x3y3),
        .W2E_di (w2e_do_x2y3),
        .W2E_so (w2e_so_x3y3),
        .W2E_ro (1'b0),
        .W2E_do (w2e_do_x3y3),
        .PE_si (node15_pesi),
        .PE_ri (node15_peri),
        .PE_di (node15_pedi),
        .PE_so (node15_peso),
        .PE_ro (node15_pero),
        .PE_do (node15_pedo)
    );

endmodule
