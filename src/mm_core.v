// Matrix multiplier core: input registers + controller + feeder + 2x2 array.

module mm_core (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        load_pulse,    // one clock wide
    input  wire        start_pulse,   // one clock wide
    input  wire [7:0]  sw,            // {first value, second value} of one row
    output wire [15:0] a_flat,        // {a11, a12, a21, a22}
    output wire [15:0] b_flat,        // {b11, b12, b21, b22}
    output wire [35:0] c_flat,        // {c11, c12, c21, c22}
    output wire [3:0]  loaded,
    output wire        done
);
    wire [3:0] a11, a12, a21, a22, b11, b12, b21, b22; // A , B
    wire [8:0] c11, c12, c21, c22;   // C

    wire       load_en, clear, run;  //control signal
    wire [1:0] load_row, step;       //control signal 

//    Instantiation of input_regs = input registers
//    Store matrices A and B: 8 values x 4 bits = 32 flip-flops.
//    Each LOAD press stores one row (two 4-bit values from the switches),
//    in this order: A row 1, A row 2, B row 1, B row 2.

    input_regs regs (
        .clk(clk), .load_en(load_en), .row(load_row), .data(sw),
        .a11(a11), .a12(a12), .a21(a21), .a22(a22),
        .b11(b11), .b12(b12), .b21(b21), .b22(b22)
    );

// Instantiation of controller module
// Controller registers (10 flip-flops total; no matrix data is stored here):
//
// Register | Bits | What it holds
// ---------+------+------------------------------------------------
// state    |  2   | Current state: LOAD, CLEAR, RUN or DONE
// cnt      |  2   | Which row the next LOAD press will store
// step     |  2   | Which of the 4 RUN steps it's on
// loaded   |  4   | One flag per row, set once that row is entered

// loaded: one flag per row (bit 0 = A row 1, bit 1 = A row 2,
//         bit 2 = B row 1, bit 3 = B row 2). 
//         Bitmask format
// After LOAD press | loaded
// -----------------+--------
//       none       |  0000
//        1         |  0001
//        2         |  0011
//        3         |  0111
//        4         |  1111     <- full = &loaded = 1, START accepted

    controller ctrl (
        .clk(clk), .rst_n(rst_n),
        .load_pulse(load_pulse), .start_pulse(start_pulse),
        .load_en(load_en), .load_row(load_row),
        .clear(clear), .run(run), .step(step),
        .done(done), .loaded(loaded)
    );

// Feeder: Feeds the inputs for the RUN state (Computation)
// skewed schedule. Row 2 of A and column 2 of B start one step late.
// Feeding and computing overlap: the PEs compute while the feeder is still
// sending values in, so the whole RUN (Computation) state takes 4 cycles
//
// Step | Feeder sends          | PEs computing
// -----+-----------------------+------------------
//   0  | A11, B11              | u11
//   1  | A12, A21, B21, B12    | u11, u12, u21
//   2  | A22, B22              | u12, u21, u22
//   3  | zeros (flush)         | u22
//
// From START: 1 CLEAR cycle + 4 RUN cycles = 5 cycles (200 ns at 25 MHz).

    reg [3:0] a1_in, a2_in, b1_in, b2_in;
    always @* begin
        a1_in = 4'd0; a2_in = 4'd0; b1_in = 4'd0; b2_in = 4'd0;
        if (run) begin
            case (step)
                2'd0: begin a1_in = a11;                 b1_in = b11;                end
                2'd1: begin a1_in = a12; a2_in = a21;    b1_in = b21; b2_in = b12;   end
                2'd2: begin              a2_in = a22;                 b2_in = b22;   end
                default: ;               // step 3: flush with zeros
            endcase
        end
    end

    // Instantiation of the systolic2x2 module (the 2x2 array of PEs).
    // Connects the array to the rest of mm_core:
    //    clear and run come from the controller (instantiated above as ctrl);
    //    .en(run) means the PEs compute only during the RUN state
    //    a1_in, a2_in, b1_in, b2_in come from the feeder (written in this module)
    //    c11-c22 are the four elements of the product matrix C

    systolic2x2 array (                                       
        .clk(clk), .rst_n(rst_n), .clear(clear), .en(run),
        .a1_in(a1_in), .a2_in(a2_in), .b1_in(b1_in), .b2_in(b2_in),
        .c11(c11), .c12(c12), .c21(c21), .c22(c22)
    );

    // Bundle each matrix into one output signal for the display (row by row).    
    assign a_flat = {a11, a12, a21, a22};  //matrix A from input_regs, 16 bits
    assign b_flat = {b11, b12, b21, b22};  //matrix B from input_regs, 16 bits
    assign c_flat = {c11, c12, c21, c22};  //matrix C from the systolic2x2 instance (array), 36 bits
endmodule
