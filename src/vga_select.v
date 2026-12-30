// The screen is divided into text cells
// It's one circuit that knows the rules for every text cell, and it's used for one cell at a time as the screen is drawn
// Decides what one text cell shows: which value, which digit, or a symbol
// Each layout column contains 2 text cells that matter (one in a top row of a matrix and one in a bottom row of a matrix)
// Pure combinational function of the layout column c (cell column minus 7).
//   A: cols 1-2 and 4-5     B: cols 9-10 and 12-13     C: cols 17-19 and 21-23
//   'x' at col 7, '=' at col 15 (top matrix row only)
// A rows show once loaded, B rows show once loaded, C shows when done.
module vga_select (
    input  wire [4:0]  c,            // layout column of the current text cell (0-24)
    input  wire        mrow,         // 0 = top matrix row, 1 = bottom
    input  wire [15:0] a_flat,       // {a11, a12, a21, a22}
    input  wire [15:0] b_flat,       // {b11, b12, b21, b22}
    input  wire [35:0] c_flat,       // {c11, c12, c21, c22}
    input  wire [3:0]  loaded,       // rows loaded in bitmask format
    input  wire        done,         // 1 when C is ready to display
    output reg  [8:0]  val,          // value of the element in this cell (A, B elements zero-extended to 9 bits) 
    output reg  [1:0]  dpos,         // 0 = hundreds, 1 = tens, 2 = ones
    output reg         show,         // 1 = draw this cell; 0 = leave blank 
    output reg         is_sym,       // 1 = this cell is a symbol, not a digit 
    output reg         sym_eq        // 1 = '=', 0 = 'x'
);
    wire [3:0] a11 = a_flat[15:12], a12 = a_flat[11:8], a21 = a_flat[7:4], a22 = a_flat[3:0]; // unpacks a_flat (A) into its elements 
    wire [3:0] b11 = b_flat[15:12], b12 = b_flat[11:8], b21 = b_flat[7:4], b22 = b_flat[3:0]; // unpacks b_flat (B) into its elements
    wire [8:0] c11 = c_flat[35:27], c12 = c_flat[26:18], c21 = c_flat[17:9], c22 = c_flat[8:0]; // unpacks c_flat (C) into its elements

    wire [3:0] a_c1 = mrow ? a21 : a11;   // A's first column, pick the element based on mrow
    wire [3:0] a_c2 = mrow ? a22 : a12;   // A's second column, pick the element based on mrow 
    wire [3:0] b_c1 = mrow ? b21 : b11;   // B's first column, pick the element based on mrow
    wire [3:0] b_c2 = mrow ? b22 : b12;   // B's second column, pick the element based on mrow
    wire [8:0] c_c1 = mrow ? c21 : c11;   // C's first column, pick the element based on mrow
    wire [8:0] c_c2 = mrow ? c22 : c12;   // C's second column, pick the element based on mrow
    wire a_ok = loaded[mrow];             // tells the display if the row of A being drawn is loaded
    wire b_ok = loaded[{1'b1, mrow}];     // tells the display if the row of B being drawn is loaded

    always @* begin
        val = 9'd0; dpos = 2'd2; show = 1'b0; is_sym = 1'b0; sym_eq = 1'b0;  // default: blank text cell (prevents latches)
        case (c)
            5'd1, 5'd2:    begin val = {5'b0, a_c1}; dpos = (c == 5'd1)  ? 2'd1 : 2'd2; show = a_ok; end // A's first column (2 digits wide): col 1 = tens, col 2 = ones; shown once that row is loaded
            5'd4, 5'd5:    begin val = {5'b0, a_c2}; dpos = (c == 5'd4)  ? 2'd1 : 2'd2; show = a_ok; end // A's second column (2 digits wide): col 4 = tens, col 5 = ones; shown once that row is loaded 
            5'd9, 5'd10:   begin val = {5'b0, b_c1}; dpos = (c == 5'd9)  ? 2'd1 : 2'd2; show = b_ok; end // B's first column (2 digits wide): col 9 = tens, col 10 = ones; shown once that row is loaded
            5'd12, 5'd13:  begin val = {5'b0, b_c2}; dpos = (c == 5'd12) ? 2'd1 : 2'd2; show = b_ok; end // B's second column (2 digits wide): col 12 = tens, col 13 = ones; shown once that row is loaded
            5'd17, 5'd18, 5'd19:
                           begin val = c_c1; dpos = c[1:0] - 2'd1; show = done; end  // C's first column (3 digits wide): col 17 = hundreds, col 18 = tens, col 19 = ones; shown when C is ready 
            5'd21, 5'd22, 5'd23:
                           begin val = c_c2; dpos = c[1:0] - 2'd1; show = done; end  // C's second column (3 digits wide): col 21 = hundreds, col 22 = tens, col 23 = ones; shown when C is ready 
            5'd7:          begin is_sym = 1'b1; sym_eq = 1'b0; show = ~mrow; end   // display 'x' (top row only)
            5'd15:         begin is_sym = 1'b1; sym_eq = 1'b1; show = ~mrow; end   // display '=' (top row only)
            default: ;   // all other columns keep the blank defaults
        endcase
    end
endmodule
