// Processing element (PE): multiply-accumulate plus pass-through registers.
// Computes and stores one element of the product matrix; the controller (en)ables it for 4 cycles after START press
// acc holds one element of the product matrix.

module pe (
    input  wire       clk,
    input  wire       rst_n,   // active-low synchronous reset
    input  wire       clear,   // synchronous clear before a new multiplication
    input  wire       en,      // ensures that each START press runs only four cycles of computation = one full matrix multiplication
    input  wire [3:0] a_in,
    input  wire [3:0] b_in,
    output reg  [3:0] a_out,   // 4 flip-flops; stores the row element of A passed to the PE on the right
    output reg  [3:0] b_out,   // 4 flip-flops; stores the column element of B passed to the PE below
    output reg  [8:0] acc      // 9 flip-flops; max element in product matrix 15*15 + 15*15 = 450; fits in 9 bits
);
    wire [7:0] prod = a_in * b_in;   // row element of matrix A multiplies column element of Matrix B

    always @(posedge clk) begin
        if (!rst_n || clear) begin // if reset is active or clear is 1, zero the registers
            a_out <= 4'd0;
            b_out <= 4'd0;
            acc   <= 9'd0; 
        end else if (en) begin
            a_out <= a_in;     // A moves to the PE on the right (arrives next clock cycle)
            b_out <= b_in;     // B moves to the PE below (arrives next clock cycle)
            acc   <= acc + prod;
        end
    end
endmodule
