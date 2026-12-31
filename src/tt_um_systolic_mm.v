module tt_um_systolic_mm #(

    parameter TICK_BITS = 16,
    parameter DISPLAY_PIPELINE = 1

) (
    input  wire [7:0] ui_in,
    output wire [7:0] uo_out,
    input  wire [7:0] uio_in,
    output wire [7:0] uio_out,
    output wire [7:0] uio_oe,
    input  wire       ena,
    input  wire       clk,
    input  wire       rst_n
);
    localparam BTN_ACTIVE_LOW = 0;

    wire tick, load_p, start_p;

    tick_gen #(.TICK_BITS(TICK_BITS)) ticker (.clk(clk), .rst_n(rst_n), .tick(tick));

    button_cond #(.ACTIVE_LOW(BTN_ACTIVE_LOW)) btn_load (
        .clk(clk), .rst_n(rst_n), .tick(tick), .btn_in(uio_in[0]), .pulse(load_p));

    button_cond #(.ACTIVE_LOW(BTN_ACTIVE_LOW)) btn_start (
        .clk(clk), .rst_n(rst_n), .tick(tick), .btn_in(uio_in[1]), .pulse(start_p));

    wire up_p, down_p, left_p, right_p;
    button_cond #(.ACTIVE_LOW(BTN_ACTIVE_LOW)) btn_up (
        .clk(clk), .rst_n(rst_n), .tick(tick), .btn_in(uio_in[4]), .pulse(up_p));
    button_cond #(.ACTIVE_LOW(BTN_ACTIVE_LOW)) btn_down (
        .clk(clk), .rst_n(rst_n), .tick(tick), .btn_in(uio_in[5]), .pulse(down_p));
    button_cond #(.ACTIVE_LOW(BTN_ACTIVE_LOW)) btn_left (
        .clk(clk), .rst_n(rst_n), .tick(tick), .btn_in(uio_in[6]), .pulse(left_p));
    button_cond #(.ACTIVE_LOW(BTN_ACTIVE_LOW)) btn_right (
        .clk(clk), .rst_n(rst_n), .tick(tick), .btn_in(uio_in[7]), .pulse(right_p));

    wire [15:0] a_flat, b_flat;
    wire [35:0] c_flat;
    wire [3:0]  loaded;
    wire        done;

    mm_core core (
        .clk(clk), .rst_n(rst_n),
        .load_pulse(load_p), .start_pulse(start_p), .sw({ui_in[0], ui_in[1], ui_in[2], ui_in[3], ui_in[4], ui_in[5], ui_in[6], ui_in[7]}),
        .a_flat(a_flat), .b_flat(b_flat), .c_flat(c_flat),
        .loaded(loaded), .done(done)
    );

    vga_display #(.PIPELINE(DISPLAY_PIPELINE)) display (
        .clk(clk), .rst_n(rst_n),
        .a_flat(a_flat), .b_flat(b_flat), .c_flat(c_flat),
        .loaded(loaded), .done(done),
        .up_p(up_p), .down_p(down_p), .left_p(left_p), .right_p(right_p),
        .vga_out(uo_out)
    );

    assign uio_out = 8'h00;
    assign uio_oe  = 8'h00;

    wire _unused = &{ena, uio_in[3:2], 1'b0};
endmodule
