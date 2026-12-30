// structural module; connects modules together; has no flip-flops
//   a1_in feeds row 1 from the left, a2_in feeds row 2.
//   b1_in feeds column 1 from the top, b2_in feeds column 2.
// Instantiates the pe module four times and wires them into a 2x2 systolic array
// Makes c11, c12, c21, c22 available to be read by mm_core
// Instantiated by mm_core

// Layout of the four PEs (A enters from the left, B from the top):
//
//            b1_in          b2_in
//              |              |
//   a1_in -> [u11] -a11_o-> [u12]
//              |              |
//            b11_o          b12_o
//              |              |
//   a2_in -> [u21] -a21_o-> [u22]

module systolic2x2 (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       clear,
    input  wire       en,
    input  wire [3:0] a1_in,
    input  wire [3:0] a2_in,
    input  wire [3:0] b1_in,
    input  wire [3:0] b2_in,
    output wire [8:0] c11,
    output wire [8:0] c12,
    output wire [8:0] c21,
    output wire [8:0] c22
);
// Internal wires between neighboring PEs. Each carries one 4-bit element per clock cycle.
    wire [3:0] a11_o;   // row 1 of matrix A: from PE 1,1 (u11) to PE 1,2 (u12)
    wire [3:0] a21_o;   // row 2 of matrix A: from PE 2,1 (u21) to PE 2,2 (u22)
    wire [3:0] b11_o;   // column 1 of matrix B: from PE 1,1 (u11) to PE 2,1 (u21)
    wire [3:0] b12_o;   // column 2 of matrix B: from PE 1,2 (u12) to PE 2,2 (u22)

    pe u11 (.clk(clk), .rst_n(rst_n), .clear(clear), .en(en), 
            .a_in(a1_in), .b_in(b1_in),
            .a_out(a11_o), .b_out(b11_o), .acc(c11));     //creates the PE layout shown above

    pe u12 (.clk(clk), .rst_n(rst_n), .clear(clear), .en(en),
            .a_in(a11_o), .b_in(b2_in),
            .a_out(),     .b_out(b12_o), .acc(c12));     //creates the PE layout shown above

    pe u21 (.clk(clk), .rst_n(rst_n), .clear(clear), .en(en),
            .a_in(a2_in), .b_in(b11_o),
            .a_out(a21_o), .b_out(),     .acc(c21));    //creates the PE layout shown above

    pe u22 (.clk(clk), .rst_n(rst_n), .clear(clear), .en(en),
            .a_in(a21_o), .b_in(b12_o),
            .a_out(),     .b_out(),      .acc(c22));   //creates the PE layout shown above

// Computation schedule (4 cycles after START, 8 useful multiply-adds)
//
// Cycle | PE    | a_in            | b_in            | acc after
// ------+-------+-----------------+-----------------+-----------------------------
//   1   | u11   | A11             | B11             | (1) A11*B11
// ------+-------+-----------------+-----------------+-----------------------------
//   2   | u11   | A12             | B21             | (2) A11*B11 + A12*B21 = C11
//   2   | u12   | A11 (from u11)  | B12             | (3) A11*B12
//   2   | u21   | A21             | B11 (from u11)  | (4) A21*B11
// ------+-------+-----------------+-----------------+-----------------------------
//   3   | u12   | A12 (from u11)  | B22             | (5) A11*B12 + A12*B22 = C12
//   3   | u21   | A22             | B21 (from u11)  | (6) A21*B11 + A22*B21 = C21
//   3   | u22   | A21 (from u21)  | B12 (from u12)  | (7) A21*B12
// ------+-------+-----------------+-----------------+-----------------------------
//   4   | u22   | A22 (from u21)  | B22 (from u12)  | (8) A21*B12 + A22*B22 = C22
//
// PEs not listed in a cycle receive zeros, so their acc does not change.
// All four results (C11, C12, C21, C22) are final after cycle 4.



endmodule
