// Stores matrices A and B, one row (two 4-bit values) per load.
//   row 0: A row 1 -> {a11, a12}      row 2: B row 1 -> {b11, b12}
//   row 1: A row 2 -> {a21, a22}      row 3: B row 2 -> {b21, b22}
// No reset on purpose: it saves area, and the controller's "loaded" flags
// keep unloaded values off the screen.
module input_regs (
    input  wire       clk,       // system clk (25 MHz)
    input  wire       load_en,   // from controller: 1 = store a row this cycle
    input  wire [1:0] row,       // from controller (load_row): which row to store
    input  wire [7:0] data,      // from the switches: two 4-bit values (one row)
    output reg  [3:0] a11, a12, a21, a22,    // reg stores A elements
    output reg  [3:0] b11, b12, b21, b22     // reg stores B elements 
);
    always @(posedge clk) begin  
        if (load_en) begin        // a valid load press (determined by controller mod) 
            case (row)
                2'd0: {a11, a12} <= data;   // row 0 (first press): split the 8 bit data and store- top 4 bits are a11, bottom 4 bits are a12
                2'd1: {a21, a22} <= data;   // row 1 (second press): split data and store into a21, a22
                2'd2: {b11, b12} <= data;   // row 2 (third press): split data and store into b11, b12
                2'd3: {b21, b22} <= data;   // row 3 (fourth press): split data and store into b21, b22
            endcase      // load_en = 0: no assignment, A and B keep their values
        end              // end of if (load_en)
    end
endmodule
