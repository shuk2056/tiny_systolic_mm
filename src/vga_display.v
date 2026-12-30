// VGA display: draws  | A |  x  | B |  =  | C |  as white text on a 640x480 screen.
//
// Text grid: 16x32 pixel cells, 5x7 font scaled 3x horizontally and 4x
// vertically. The matrix rows sit on cell rows 6 and 7. Layout columns
// (cell column minus 7), left to right:
//    0 bar | 1-2 A1x | 4-5 A2x | 6 bar | 7 'x' | 8 bar | 9-10 B.1 | 12-13 B.2
//    14 bar | 15 '=' | 16 bar | 17-19 C.1 | 21-23 C.2 | 24 bar
// The bars are continuous vertical lines (cyan) spanning both matrix rows.
// A and B rows appear as they are loaded; C appears when the multiply is done.
//
// PIPELINE = 1: the character for the NEXT cell is computed in short register
//   stages during the 16 clocks of the current cell, so it meets timing on a
//   slow FPGA such as the iCE40 UP5K at 25 MHz. Costs about 60 extra flip-flops.
// PIPELINE = 0: the whole decode is one combinational path,
// too slow for the UP5K at 25 MHz.

module vga_display #(
    parameter PIPELINE = 1 
) (
    input  wire        clk,       // pixel clock 25 MHz
    input  wire        rst_n,     // active low reset
    input  wire [15:0] a_flat,    // {a11, a12, a21, a22}
    input  wire [15:0] b_flat,    // {b11, b12, b21, b22}
    input  wire [35:0] c_flat,    // {c11, c12, c21, c22}
    input  wire [3:0]  loaded,    // A row 1, A row 2, B row 1, B row 2
    input  wire        done,      // 1 when C is ready
    output reg  [7:0]  vga_out    // 8-bit display signal; carries the color of the one pixel being drawn, plus the two sync signals
);
    wire [9:0] hpos, vpos;  // horizontal position of pixel, vertical position of a pixel (from vga_timing)
    wire       hsync, vsync; // sync signals (from vga_timing)

    vga_timing timing (.clk(clk), .rst_n(rst_n),       // gives the display its pixel position and sync signals 
                       .hpos(hpos), .vpos(vpos), .hsync(hsync), .vsync(vsync));

    wire [5:0] hcell = hpos[9:4];   // which cell column; 0 to 49
    wire [3:0] hoff  = hpos[3:0];   // which pixel inside the cell, horizontal position; 0 to 15     
    wire [3:0] vcell = vpos[8:5];   // which cell row; 0 to 14 visible
    wire [4:0] voff  = vpos[4:0];   // which pixel inside the cell, vertical position; 0 to 31

    wire visible = (hpos < 10'd640) && (vpos < 10'd480);  // 1 when the current pixel is in the visible 640x480 area
    wire in_rows = (vcell == 4'd6) || (vcell == 4'd7);    // 1 when pixel is in band of display where matrix rows are (cell rows 6 and 7)
    wire mrow    = (vcell == 4'd7);        // 0 = top matrix row, 1 = bottom

    // returns bar_of=1 if the layout column is one of the six bar columns (the | brackets)
    function bar_of(input [4:0] col);      // input [4:0] col is the function's input 
        bar_of = (col == 5'd0) || (col == 5'd6)  || (col == 5'd8) ||    
                 (col == 5'd14) || (col == 5'd16) || (col == 5'd24);
    endfunction

    // 0-9 digits, 10 'x', 11 '=', 15 blank. Leading zeros are blanked.
    // decides the character that a text cell shows and encodes the character as 4 bits
    function [3:0] charcode(input show, input is_sym, input sym_eq,  // takes vga_selects outputs and BCD converter's outputs; uses them as inputs
                            input [1:0] dpos, input [2:0] h, input [3:0] t, input [3:0] o); 
        reg blank_h, blank_t;     // flags: which leading zeros to hide (local to the function, not flip-flops)
        begin
            blank_h = (h == 3'd0);               // 1 if the hundreds digit is 0 (leading 0)
            blank_t = blank_h && (t == 4'd0);    // 1 if the tens digit and hundreds digit are both leading 0s
            if (!show)        charcode = 4'd15;  // cell not shown: code = 15 is blank, glyph doesn't have a shape for it
            else if (is_sym)  charcode = sym_eq ? 4'd11 : 4'd10; // symbol cell: sym_eq=1 symbol is code 11 '=', otherwise code 10 'x'
            else case (dpos)    // otherwise it's a digit:
                2'd0:    charcode = blank_h ? 4'd15 : {1'b0, h};  // hundreds (blank if a leading 0); h is 0-extended to 4 bits
                2'd1:    charcode = blank_t ? 4'd15 : t;          // tens (blank if a leading 0)
                default: charcode = o;                            // ones always shown 
            endcase
        end
    endfunction

    // Each glyph is 35 bits: 7 rows of 5 bits, written with underscores between the rows:
    // Each bit is one font pixel ; 1 = lit; row 0 = first 5 bits is the top row of the character
    // This looks up the shape of a character from a table so that the pixel logic knows which pixels to turn on for a given digit/symbol
    function [34:0] glyph(input [3:0] code);
        case (code)
            4'd0:  glyph = 35'b01110_10001_10011_10101_11001_10001_01110;  // 0
            4'd1:  glyph = 35'b00100_01100_00100_00100_00100_00100_01110;  // 1 
            4'd2:  glyph = 35'b01110_10001_00001_00010_00100_01000_11111;  // 2
            4'd3:  glyph = 35'b11111_00010_00100_00010_00001_10001_01110;  // 3
            4'd4:  glyph = 35'b00010_00110_01010_10010_11111_00010_00010;  // 4
            4'd5:  glyph = 35'b11111_10000_11110_00001_00001_10001_01110;  // 5
            4'd6:  glyph = 35'b00110_01000_10000_11110_10001_10001_01110;  // 6
            4'd7:  glyph = 35'b11111_00001_00010_00100_01000_01000_01000;  // 7
            4'd8:  glyph = 35'b01110_10001_10001_01110_10001_10001_01110;  // 8
            4'd9:  glyph = 35'b01110_10001_10001_01111_00001_00010_01100;  // 9
            4'd10: glyph = 35'b00000_00000_10001_01010_00100_01010_10001;  // x
            4'd11: glyph = 35'b00000_00000_11111_00000_11111_00000_00000;  // =
            default: glyph = 35'd0;    // blank text cell 
        endcase
    endfunction

    // per-cell results: character, "inside the text box", "bar column"
    wire [3:0] ch_cell;    // character code for the current cell (0-9, 10 'x', 11 '=', 15 blank)
    wire       box_cell, bar_cell;    // box_cell: cell is in the matrix area; bar_cell: cell is a bracket column

    generate       // starts a block that tells the synthesis tool what hardware to build, based on a parameter
    if (PIPELINE) begin : g_pipe  // version 1: 5-stage pipeline (built when PIPELINE = 1)
        // Work one cell ahead of the beam. A cell lasts 16 clocks and the
        // pipeline needs 5, so the answer is ready before the cell starts.
        wire [5:0] hcell_n = hcell + 6'd1;          // next cell column 
        wire [4:0] c_n     = hcell_n[4:0] - 5'd7;   // layout column of the next cell 
        wire       box_n   = (hcell_n >= 6'd7) && (hcell_n <= 6'd31) && in_rows;  // 1 if the next cell is in the matrix area 

        // stage 1: layout column
        // stores the next cell's basic facts in registers
        reg [4:0] p1_c;  // the next cell's layout column (from c_n)
        reg       p1_mrow, p1_box, p1_bar;    // p1_mrow: which matrix row it's on; p1_box: whether it's inside the matrix area; 
                                              // p1_bar: whether it's a matrix bracket column 
        always @(posedge clk) begin           // clocked always block
            p1_c    <= c_n;                   // c_n stored in p1_c
            p1_mrow <= mrow;                  // mrow stored in p1_mrow
            p1_box  <= box_n;                 // box_n stored in p1_box
            p1_bar  <= box_n && bar_of(c_n);  // a bracket only inside the matrix area
        end

        // stage 2: which value / symbol
        wire [8:0] s_val; wire [1:0] s_dpos; wire s_show, s_sym, s_eq;
        vga_select sel (.c(p1_c), .mrow(p1_mrow),           // instantiates vga_select to decide which value/ symbol to send to the stage 2 registers in the following lines
                        .a_flat(a_flat), .b_flat(b_flat), .c_flat(c_flat),
                        .loaded(loaded), .done(done),
                        .val(s_val), .dpos(s_dpos), .show(s_show),
                        .is_sym(s_sym), .sym_eq(s_eq));
        reg [8:0] p2_val;    // value to show (from vga_select)
        reg [1:0] p2_dpos;   // which digit: 0 hundreds, 1 tens, 2 ones
        reg       p2_show, p2_sym, p2_eq, p2_box, p2_bar;  // show, symbol, '=' or 'x'; box/bar flags carried from stage 1
        always @(posedge clk) begin     // stores vga_select's outputs in stage 2 registers 
            p2_val <= s_val; p2_dpos <= s_dpos; p2_show <= s_show;
            p2_sym <= s_sym; p2_eq <= s_eq; p2_box <= p1_box; p2_bar <= p1_bar;
        end

        // stage 3: hundreds digit
        wire [2:0] d_h; wire [6:0] d_r;     // hundreds digit, remainder

        dec_hundreds dh (.v(p2_val), .h(d_h), .r(d_r));  // instance; first half of the BCD conversion; value to hundreds + remainder
        reg [2:0] p3_h;  // hundreds digit
        reg [6:0] p3_r;  // remainder; 0 to 99
        reg [1:0] p3_dpos; // carried from stage 2
        reg       p3_show, p3_sym, p3_eq, p3_box, p3_bar;  // carried from stage 2
        always @(posedge clk) begin     // store the hundreds digit and remainder; carry the rest along
            p3_h <= d_h; p3_r <= d_r; p3_dpos <= p2_dpos; p3_show <= p2_show;
            p3_sym <= p2_sym; p3_eq <= p2_eq; p3_box <= p2_box; p3_bar <= p2_bar;
        end

        // stage 4: tens and ones
        wire [3:0] d_t, d_o;    // tens digit, ones digit
        dec_tens_ones dto (.r(p3_r), .t(d_t), .o(d_o)); // instance; second half of the BCD conversion; remainder to tens + ones
        reg [2:0] p4_h; // hundreds digit (from stage 3)
        reg [3:0] p4_t, p4_o;   // tens digit, ones digit (new)
        reg [1:0] p4_dpos;      // carried from stage 3
        reg       p4_show, p4_sym, p4_eq, p4_box, p4_bar; // stage 4 registers
        always @(posedge clk) begin    // store the new tens and ones digits; carry the stage 3 values along
            p4_h <= p3_h; p4_t <= d_t; p4_o <= d_o; p4_dpos <= p3_dpos; p4_show <= p3_show;
            p4_sym <= p3_sym; p4_eq <= p3_eq; p4_box <= p3_box; p4_bar <= p3_bar;
        end

        // stage 5: character code
        reg [3:0] p5_ch;     // character code
        reg       p5_box, p5_bar;   // p5_box=in matrix ; p5_bar=matrix bracket column
        always @(posedge clk) begin   // store char codes, p5_box, p5_bar in registers 
            p5_ch  <= charcode(p4_show, p4_sym, p4_eq, p4_dpos, p4_h, p4_t, p4_o); // choose the character from the digits and vga_select's choices
            p5_box <= p4_box;
            p5_bar <= p4_bar;
        end

        // hand over to the pixel logic exactly at the cell boundary
        reg [3:0] ch_r;    // character code of the cell being drawn
        reg       box_r, bar_r;  // its matrix-area and bracket-column flags
        always @(posedge clk) begin   
            if (hoff == 4'd15) begin  // if at last pixel of the current cell then load the next cell's results 
                ch_r <= p5_ch; box_r <= p5_box; bar_r <= p5_bar;
            end // otherwise hold the cell data
        end
// connect the pipelined results to the shared per-cell wires used by the pixel logic
        assign ch_cell  = ch_r;    
        assign box_cell = box_r;   
        assign bar_cell = bar_r;   

    end else begin : g_comb // PIPELINE = 0: one-step version for the current cell (not used in this build)
        wire [4:0] c_cur   = hcell[4:0] - 5'd7;
        wire       box_cur = (hcell >= 6'd7) && (hcell <= 6'd31) && in_rows;

        wire [8:0] s_val; wire [1:0] s_dpos; wire s_show, s_sym, s_eq;
        vga_select sel (.c(c_cur), .mrow(mrow),
                        .a_flat(a_flat), .b_flat(b_flat), .c_flat(c_flat),
                        .loaded(loaded), .done(done),
                        .val(s_val), .dpos(s_dpos), .show(s_show),
                        .is_sym(s_sym), .sym_eq(s_eq));
        wire [2:0] d_h; wire [3:0] d_t, d_o;
        bin2dec9 conv (.v(s_val), .h(d_h), .t(d_t), .o(d_o));

        assign ch_cell  = charcode(s_show, s_sym, s_eq, s_dpos, d_h, d_t, d_o);
        assign box_cell = box_cur;
        assign bar_cell = box_cur && bar_of(c_cur);
    end
    endgenerate

    // pixel level: bars and glyph bits
    wire bar_px = bar_cell && (hoff == 4'd7 || hoff == 4'd8);  // bracket line: middle 2 pixels of a bar cell, full height

    reg [2:0] gcol;  // font column (0-4) for this pixel: hoff grouped in threes (3x horizontal scaling)
    reg       gcol_ok; // 1 if the pixel is inside the 15-pixel-wide glyph; 0 for the 1-pixel gap (hoff = 15)
    always @* begin  // combinational block that maps the pixel's column to a font column
        gcol_ok = 1'b1; // default: inside the glyph (cleared below for the gap)
        case (hoff)     // group the 16 pixel columns into 5 font columns, 3 pixels each
            4'd0, 4'd1, 4'd2:    gcol = 3'd0;  // font column 0
            4'd3, 4'd4, 4'd5:    gcol = 3'd1;  // font column 1
            4'd6, 4'd7, 4'd8:    gcol = 3'd2;  // font column 2
            4'd9, 4'd10, 4'd11:  gcol = 3'd3;  // font column 3
            4'd12, 4'd13, 4'd14: gcol = 3'd4;  // font column 4
            default:             begin gcol = 3'd0; gcol_ok = 1'b0; // hoff= 15; blank gap between characters 
             end
        endcase
    end

// scales up the 5x7 font pixel window vertically and decides if it is on; converts font pixels to screen pixels 
    wire [2:0] grow    = voff[4:2];                // font row = voff / 4 (each font row is 4 screen pixels tall)
    wire       grow_ok = (grow != 3'd7);           // rows 0-6 are the glyph; row 7 (voff 28-31) is the gap below it
    wire [2:0] grow_c  = grow_ok ? grow : 3'd6;    // keep the row in range 0-6 for the lookup below
    wire [34:0] gl     = glyph(ch_cell);           // the 35-bit shape of the current character
    wire [5:0]  gshift = (6'd6 - {3'b000, grow_c}) * 6'd5; // bit position where this row starts
    wire [4:0]  rowbits = gl[gshift +: 5];                 // the 5 bits of this row
    wire        ink     = gcol_ok && grow_ok && rowbits[3'd4 - gcol];  // decides if the pixel is lit 

    wire txt_px = box_cell && ink; // 1 if the pixel is lit text: in the matrix area (box_cell) and ink = 1.

    // initials "NS" in the bottom-right corner
    // same 5x7 font at about 85% of the digit size: each letter is 13x24 pixels
    // (digits are 15x28). N at x 592 to 604, S at x 608 to 620, y 440 to 463.
    localparam [9:0] INIT_X = 10'd592;  // screen column of the initials' left edge
    localparam [9:0] INIT_Y = 10'd440;  // screen row of the initials' top edge

    wire [9:0] ix = hpos - INIT_X; // screen pixel's column, counted from the initials' left edge
                                   // converts screen 592-620 to 0-28, so the initials logic uses simple numbers
    wire [9:0] iy = vpos - INIT_Y; // same concept as ix; screen pixel's row, counted from the initials' top edge
    wire in_init  = (hpos >= INIT_X) && (hpos < INIT_X + 10'd29) &&
                    (vpos >= INIT_Y) && (vpos < INIT_Y + 10'd24);  // 1 if the pixel is inside the 29 x 24 initials box

    wire       iletter = ix[4];          // which letter: 0 = N (ix 0-15), 1 = S (ix 16 and up; S starts 16 pixels after N)
    wire [3:0] ilx     = ix[3:0];        // 0 to 12 inside a letter, 13 to 15 is the gap

    
    // 13 pixels across 5 font columns: widths 3,2,3,2,3
    reg [2:0] icol;      // font column 
    reg       icol_ok;   // 1 when the pixel is inside the letter; 0 in the 3-pixel gap
    always @* begin      // combinational logic; maps the pixel's column inside a letter (ilx) to a font column 
        icol_ok = 1'b1;  // default: inside the letter (cleared below for the gap)
        case (ilx)
            4'd0, 4'd1, 4'd2:   icol = 3'd0;
            4'd3, 4'd4:         icol = 3'd1;
            4'd5, 4'd6, 4'd7:   icol = 3'd2;
            4'd8, 4'd9:         icol = 3'd3;
            4'd10, 4'd11, 4'd12: icol = 3'd4;
            default:            begin icol = 3'd0; icol_ok = 1'b0; end
        endcase
    end

    // 24 pixels across 7 font rows: heights 4,3,4,3,4,3,3
    reg [2:0] irow;  // font row
    always @* begin  // combinational logic; maps the pixel's row inside a letter (iy) to a font row
        case (iy[4:0]) // iy is 0-23 inside the box (in_init excludes the rest), so 5 bits are enough
            5'd0, 5'd1, 5'd2, 5'd3:     irow = 3'd0;
            5'd4, 5'd5, 5'd6:           irow = 3'd1;
            5'd7, 5'd8, 5'd9, 5'd10:    irow = 3'd2;
            5'd11, 5'd12, 5'd13:        irow = 3'd3;
            5'd14, 5'd15, 5'd16, 5'd17: irow = 3'd4;
            5'd18, 5'd19, 5'd20:        irow = 3'd5;
            default:                    irow = 3'd6;
        endcase
    end

    wire [34:0] igl = iletter ? 35'b01111_10000_10000_01110_00001_00001_11110    // shape of S (iletter = 1)
                              : 35'b10001_11001_10101_10011_10001_10001_10001;   // shape of N (iletter = 0)
    wire [5:0]  ishift   = (6'd6 - {3'b000, irow}) * 6'd5; // bit position where this font row starts
    wire [4:0]  irowbits = igl[ishift +: 5];  // the 5 bits of this font row
    wire        init_px  = in_init && icol_ok && irowbits[3'd4 - icol];  // 1 if lit: in the box, in a letter, font bit is 1

    // color: bars cyan, all text white
    reg [1:0] red, grn, blu; // color of the current pixel, 2 bits each (3 = full brightness)
    always @* begin  // combinational block that decides color of current pixel (digits, symbols and brackets)
        red = 2'd0; grn = 2'd0; blu = 2'd0;  // default: black (also prevents latches)
        if (visible) begin                   // only color pixels in the visible area
            if (bar_px) begin                // bracket line: cyan (green + blue)
                grn = 2'd3; blu = 2'd3;  
            end else if (txt_px || init_px) begin    // digits, symbols or initials: white
                red = 2'd3; grn = 2'd3; blu = 2'd3;
            end
        end
    end

    always @(posedge clk) begin   // registered output; held for one clock: the current pixel's colors, two sync signals; in TinyVGA Pmod order
        vga_out <= {hsync, blu[0], grn[0], red[0], vsync, blu[1], grn[1], red[1]};
    end
endmodule
