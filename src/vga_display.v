module vga_display #(
    parameter PIPELINE = 1
) (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [15:0] a_flat,
    input  wire [15:0] b_flat,
    input  wire [35:0] c_flat,
    input  wire [3:0]  loaded,
    input  wire        done,
    input  wire        up_p,
    input  wire        down_p,
    input  wire        left_p,
    input  wire        right_p,
    output reg  [7:0]  vga_out
);
    wire [9:0] hpos, vpos;
    wire       hsync, vsync;

    vga_timing timing (.clk(clk), .rst_n(rst_n),
                       .hpos(hpos), .vpos(vpos), .hsync(hsync), .vsync(vsync));

    wire [5:0] hcell = hpos[9:4];
    wire [3:0] hoff  = hpos[3:0];
    wire [3:0] vcell = vpos[8:5];
    wire [4:0] voff  = vpos[4:0];

    wire visible = (hpos < 10'd640) && (vpos < 10'd480);

    reg [3:0] xpos, ypos;
    always @(posedge clk) begin
        if (!rst_n) begin
            xpos <= 4'd7;
            ypos <= 4'd6;
        end else begin
            if (left_p  && xpos != 4'd1)  xpos <= xpos - 4'd1;
            if (right_p && xpos != 4'd15) xpos <= xpos + 4'd1;
            if (up_p    && ypos != 4'd0)  ypos <= ypos - 4'd1;
            if (down_p  && ypos != 4'd13) ypos <= ypos + 4'd1;
        end
    end
    wire [5:0] xend  = {2'b00, xpos} + 6'd24;

    wire in_rows = (vcell == ypos) || (vcell == ypos + 4'd1);
    wire mrow    = (vcell == ypos + 4'd1);

    function bar_of(input [4:0] col);
        bar_of = (col == 5'd0) || (col == 5'd6)  || (col == 5'd8) ||
                 (col == 5'd14) || (col == 5'd16) || (col == 5'd24);
    endfunction

    function [3:0] charcode(input show, input is_sym, input sym_eq,
                            input [1:0] dpos, input [2:0] h, input [3:0] t, input [3:0] o);
        reg blank_h, blank_t;
        begin
            blank_h = (h == 3'd0);
            blank_t = blank_h && (t == 4'd0);
            if (!show)        charcode = 4'd15;
            else if (is_sym)  charcode = sym_eq ? 4'd11 : 4'd10;
            else case (dpos)
                2'd0:    charcode = blank_h ? 4'd15 : {1'b0, h};
                2'd1:    charcode = blank_t ? 4'd15 : t;
                default: charcode = o;
            endcase
        end
    endfunction

    function [34:0] glyph(input [3:0] code);
        case (code)
            4'd0:  glyph = 35'b01110_10001_10011_10101_11001_10001_01110;
            4'd1:  glyph = 35'b00100_01100_00100_00100_00100_00100_01110;
            4'd2:  glyph = 35'b01110_10001_00001_00010_00100_01000_11111;
            4'd3:  glyph = 35'b11111_00010_00100_00010_00001_10001_01110;
            4'd4:  glyph = 35'b00010_00110_01010_10010_11111_00010_00010;
            4'd5:  glyph = 35'b11111_10000_11110_00001_00001_10001_01110;
            4'd6:  glyph = 35'b00110_01000_10000_11110_10001_10001_01110;
            4'd7:  glyph = 35'b11111_00001_00010_00100_01000_01000_01000;
            4'd8:  glyph = 35'b01110_10001_10001_01110_10001_10001_01110;
            4'd9:  glyph = 35'b01110_10001_10001_01111_00001_00010_01100;
            4'd10: glyph = 35'b00000_00000_10001_01010_00100_01010_10001;
            4'd11: glyph = 35'b00000_00000_11111_00000_11111_00000_00000;
            default: glyph = 35'd0;
        endcase
    endfunction

    wire [3:0] ch_cell;
    wire       box_cell, bar_cell;

    generate
    if (PIPELINE) begin : g_pipe

        wire [5:0] hcell_n = hcell + 6'd1;
        wire [4:0] c_n     = hcell_n[4:0] - {1'b0, xpos};
        wire       box_n   = (hcell_n >= {2'b00, xpos}) && (hcell_n <= xend) && in_rows;

        reg [4:0] p1_c;
        reg       p1_mrow, p1_box, p1_bar;
        always @(posedge clk) begin
            p1_c    <= c_n;
            p1_mrow <= mrow;
            p1_box  <= box_n;
            p1_bar  <= box_n && bar_of(c_n);
        end

        wire [8:0] s_val; wire [1:0] s_dpos; wire s_show, s_sym, s_eq;
        vga_select sel (.c(p1_c), .mrow(p1_mrow),
                        .a_flat(a_flat), .b_flat(b_flat), .c_flat(c_flat),
                        .loaded(loaded), .done(done),
                        .val(s_val), .dpos(s_dpos), .show(s_show),
                        .is_sym(s_sym), .sym_eq(s_eq));
        reg [8:0] p2_val;
        reg [1:0] p2_dpos;
        reg       p2_show, p2_sym, p2_eq, p2_box, p2_bar;
        always @(posedge clk) begin
            p2_val <= s_val; p2_dpos <= s_dpos; p2_show <= s_show;
            p2_sym <= s_sym; p2_eq <= s_eq; p2_box <= p1_box; p2_bar <= p1_bar;
        end

        wire [2:0] d_h; wire [6:0] d_r;
        dec_hundreds dh (.v(p2_val), .h(d_h), .r(d_r));
        reg [2:0] p3_h;
        reg [6:0] p3_r;
        reg [1:0] p3_dpos;
        reg       p3_show, p3_sym, p3_eq, p3_box, p3_bar;
        always @(posedge clk) begin
            p3_h <= d_h; p3_r <= d_r; p3_dpos <= p2_dpos; p3_show <= p2_show;
            p3_sym <= p2_sym; p3_eq <= p2_eq; p3_box <= p2_box; p3_bar <= p2_bar;
        end

        wire [3:0] d_t, d_o;
        dec_tens_ones dto (.r(p3_r), .t(d_t), .o(d_o));
        reg [2:0] p4_h;
        reg [3:0] p4_t, p4_o;
        reg [1:0] p4_dpos;
        reg       p4_show, p4_sym, p4_eq, p4_box, p4_bar;
        always @(posedge clk) begin
            p4_h <= p3_h; p4_t <= d_t; p4_o <= d_o; p4_dpos <= p3_dpos; p4_show <= p3_show;
            p4_sym <= p3_sym; p4_eq <= p3_eq; p4_box <= p3_box; p4_bar <= p3_bar;
        end

        reg [3:0] p5_ch;
        reg       p5_box, p5_bar;
        always @(posedge clk) begin
            p5_ch  <= charcode(p4_show, p4_sym, p4_eq, p4_dpos, p4_h, p4_t, p4_o);
            p5_box <= p4_box;
            p5_bar <= p4_bar;
        end

        reg [3:0] ch_r;
        reg       box_r, bar_r;
        always @(posedge clk) begin
            if (hoff == 4'd15) begin
                ch_r <= p5_ch; box_r <= p5_box; bar_r <= p5_bar;
            end
        end

        assign ch_cell  = ch_r;
        assign box_cell = box_r;
        assign bar_cell = bar_r;
    end else begin : g_comb
        wire [4:0] c_cur   = hcell[4:0] - {1'b0, xpos};
        wire       box_cur = (hcell >= {2'b00, xpos}) && (hcell <= xend) && in_rows;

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

    wire bar_px = bar_cell && (hoff == 4'd7 || hoff == 4'd8);

    reg [2:0] gcol;
    reg       gcol_ok;
    always @* begin
        gcol_ok = 1'b1;
        case (hoff)
            4'd0, 4'd1, 4'd2:    gcol = 3'd0;
            4'd3, 4'd4, 4'd5:    gcol = 3'd1;
            4'd6, 4'd7, 4'd8:    gcol = 3'd2;
            4'd9, 4'd10, 4'd11:  gcol = 3'd3;
            4'd12, 4'd13, 4'd14: gcol = 3'd4;
            default:             begin gcol = 3'd0; gcol_ok = 1'b0; end
        endcase
    end

    wire [2:0] grow    = voff[4:2];
    wire       grow_ok = (grow != 3'd7);
    wire [2:0] grow_c  = grow_ok ? grow : 3'd6;
    wire [34:0] gl     = glyph(ch_cell);
    wire [5:0]  gshift = (6'd6 - {3'b000, grow_c}) * 6'd5;
    wire [4:0]  rowbits = gl[gshift +: 5];
    wire        ink     = gcol_ok && grow_ok && rowbits[3'd4 - gcol];

    wire txt_px = box_cell && ink;

    localparam [9:0] INIT_X = 10'd592;
    localparam [9:0] INIT_Y = 10'd440;

    wire [9:0] ix = hpos - INIT_X;
    wire [9:0] iy = vpos - INIT_Y;
    wire in_init  = (hpos >= INIT_X) && (hpos < INIT_X + 10'd29) &&
                    (vpos >= INIT_Y) && (vpos < INIT_Y + 10'd24);
    wire       iletter = ix[4];
    wire [3:0] ilx     = ix[3:0];

    reg [2:0] icol;
    reg       icol_ok;
    always @* begin
        icol_ok = 1'b1;
        case (ilx)
            4'd0, 4'd1, 4'd2:   icol = 3'd0;
            4'd3, 4'd4:         icol = 3'd1;
            4'd5, 4'd6, 4'd7:   icol = 3'd2;
            4'd8, 4'd9:         icol = 3'd3;
            4'd10, 4'd11, 4'd12: icol = 3'd4;
            default:            begin icol = 3'd0; icol_ok = 1'b0; end
        endcase
    end

    reg [2:0] irow;
    always @* begin
        case (iy[4:0])
            5'd0, 5'd1, 5'd2, 5'd3:     irow = 3'd0;
            5'd4, 5'd5, 5'd6:           irow = 3'd1;
            5'd7, 5'd8, 5'd9, 5'd10:    irow = 3'd2;
            5'd11, 5'd12, 5'd13:        irow = 3'd3;
            5'd14, 5'd15, 5'd16, 5'd17: irow = 3'd4;
            5'd18, 5'd19, 5'd20:        irow = 3'd5;
            default:                    irow = 3'd6;
        endcase
    end

    wire [34:0] igl = iletter ? 35'b01111_10000_10000_01110_00001_00001_11110
                              : 35'b10001_11001_10101_10011_10001_10001_10001;
    wire [5:0]  ishift   = (6'd6 - {3'b000, irow}) * 6'd5;
    wire [4:0]  irowbits = igl[ishift +: 5];
    wire        init_px  = in_init && icol_ok && irowbits[3'd4 - icol];

    reg [1:0] red, grn, blu;
    always @* begin
        red = 2'd0; grn = 2'd0; blu = 2'd0;
        if (visible) begin
            if (bar_px) begin
                grn = 2'd3; blu = 2'd3;
            end else if (txt_px || init_px) begin
                red = 2'd3; grn = 2'd3; blu = 2'd3;
            end
        end
    end

    always @(posedge clk) begin
        vga_out <= {hsync, blu[0], grn[0], red[0], vsync, blu[1], grn[1], red[1]};
    end
endmodule
