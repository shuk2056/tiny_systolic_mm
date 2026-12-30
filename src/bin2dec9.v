// Combinational binary to decimal digits for values 0..511.
// Uses compare chains instead of a divider, which is much smaller in gates.
// Split into two stages so the display can pipeline them on a slow FPGA.

// Stage 1: hundreds digit and the remainder 0-99
module dec_hundreds (
    input  wire [8:0] v,  // v is the binary number to convert (0-511)
    output reg  [2:0] h,  // h is the hundreds digit (0-5) 
    output reg  [6:0] r   // r is the remainder (v mod 100, 0-99)
);
    always @* begin 
        if      (v >= 9'd500) begin h = 3'd5; r = v - 9'd500; end    // if v is greater than or equal to 500 h is 5; r is v - 500
        else if (v >= 9'd400) begin h = 3'd4; r = v - 9'd400; end    // if v is greater than or equal to 400 h is 4; r is v - 400
        else if (v >= 9'd300) begin h = 3'd3; r = v - 9'd300; end    // if v is greater than or equal to 300 h is 3; r is v - 300
        else if (v >= 9'd200) begin h = 3'd2; r = v - 9'd200; end    // if v is greater than or equal to 200 h is 2; r is v - 200 
        else if (v >= 9'd100) begin h = 3'd1; r = v - 9'd100; end    // if v is greater than or equal to 100 h is 1; r is v - 100
        else                  begin h = 3'd0; r = v[6:0];     end    // if v is less than 100 h is 0; r is v (in 7 bits)
    end
endmodule

// Stage 2: tens and ones digits from a remainder 0-99
module dec_tens_ones (
    input  wire [6:0] r,     // r is the remainder 
    output reg  [3:0] t,     // t is the tens place
    output wire [3:0] o      // o is the ones place
);
    always @* begin
        if      (r >= 7'd90) t = 4'd9;  // if r is greater than or equal to 90 t is 9
        else if (r >= 7'd80) t = 4'd8;  // if r is greater than or equal to 80 t is 8
        else if (r >= 7'd70) t = 4'd7;  // if r is greater than or equal to 70 t is 7
        else if (r >= 7'd60) t = 4'd6;  // if r is greater than or equal to 60 t is 6
        else if (r >= 7'd50) t = 4'd5;  // if r is greater than or equal to 50 t is 5
        else if (r >= 7'd40) t = 4'd4;  // if r is greater than or equal to 40 t is 4
        else if (r >= 7'd30) t = 4'd3;  // if r is greater than or equal to 30 t is 3
        else if (r >= 7'd20) t = 4'd2;  // if r is greater than or equal to 20 t is 2
        else if (r >= 7'd10) t = 4'd1;  // if r is greater than or equal to 10 t is 1
        else                 t = 4'd0;  // if r is less than 10 t is 0 
    end

    wire [6:0] t10 = ({3'b000, t} << 3) + ({3'b000, t} << 1);   // multiply t by 10 so that we can subtract t*10 to get the ones digit
                                                                // zero-extend t by 3 bits so the shifts don't overflow
    wire [6:0] od  = r - t10;         // ones digit: remainder minus t10
    assign o = od[3:0];               // ones digit assigned to o (low 4 bits of od)
endmodule

// Both stages back to back (used when the display is not pipelined)
module bin2dec9 (           
    input  wire [8:0] v,   // binary number to convert
    output wire [2:0] h,   // hundreds digit
    output wire [3:0] t,   // tens digit 
    output wire [3:0] o    // ones digit 
);  
    wire [6:0] r;         // remainder (v mod 100), connects stage 1 to stage 2
    dec_hundreds s1 (.v(v), .h(h), .r(r));    // instantiation that produces hundreds digit and remainder
    dec_tens_ones s2 (.r(r), .t(t), .o(o));   // instantiation that produces tens digit and ones digit from remainder
endmodule
