// Tiny Tapeout top level: 2x2 systolic matrix multiplier with VGA output
// This is the top module: its ports are the chip's real pins
// Instantiates the button logic, the multiplier core and the VGA display
//
// Pin map
//   ui_in[7:0]   switches. The demo board wires DIP switch 1 to ui_in[0], so the bits
//                are reversed: switches 1-4 = first value (switch 1 = MSB),
//                switches 5-8 = second value (switch 5 = MSB).
//   uio_in[0]    LOAD button  (stores one row: two 4-bit values)
//   uio_in[1]    START button (after all four rows are loaded)
//   uio_in[7:2]  unused inputs (bidirectional pins configured as inputs)
//   uo_out[7:0]  TinyVGA Pmod: {hsync, B0, G0, R0, vsync, B1, G1, R1}
//   clk, rst_n   board clock (set to 25 MHz for VGA) and active-low reset
//
// Load order: A row 1, A row 2, B row 1, B row 2. Then press START.
//
// Module hierarchy:
//   tt_um_systolic_mm
//   |-- tick_gen          shared slow tick for debouncing
//   |-- button_cond x2    LOAD and START buttons -> one-clock pulses
//   |-- mm_core           input registers, controller, feeder, 2x2 array
//   `-- vga_display       draws A x B = C and the initials on the monitor

module tt_um_systolic_mm #(
    // Parameters: settings with default values that can be overridden when the
    // module is instantiated. The board uses the defaults; the testbench sets TICK_BITS = 3 so simulation runs faster.

    parameter TICK_BITS = 16,         // debounce tick = 2^TICK_BITS clocks (about 2.6 ms at 25 MHz)
    parameter DISPLAY_PIPELINE = 1    // 1 = pipelined display, meets 25 MHz on the FPGA
                                      // 0 = fewer flip-flops
) (   
    input  wire [7:0] ui_in,         // dedicated inputs, 8 switches
    output wire [7:0] uo_out,        // output signals to VGA pmod
    input  wire [7:0] uio_in,        // bidirectional pins as inputs; LOAD = bit 0; START = bit 1
    output wire [7:0] uio_out,       // bidirectional pins unused, driven to 0 
    output wire [7:0] uio_oe,        // output enables: all 0, so every bidirectional pin is an input
    input  wire       ena,           // unused, high when the project is selected on the ASIC
    input  wire       clk,           // board clock 25 MHz
    input  wire       rst_n          // active low reset 
);
    localparam BTN_ACTIVE_LOW = 0;   // buttons are active-high: 1 when pressed

    wire tick, load_p, start_p;   // 3 one bit wires, tick is used for debouncing, load_p is a one clock pulse each time load is pressed
                                  // start_p is a one clock pulse each time start is pressed 

    tick_gen #(.TICK_BITS(TICK_BITS)) ticker (.clk(clk), .rst_n(rst_n), .tick(tick));    // tick_gen instantiation: one tick shared by both debouncers


    button_cond #(.ACTIVE_LOW(BTN_ACTIVE_LOW)) btn_load (     // load button; raw signal on uio_in[0] to clean one-clock pulse load_p
        .clk(clk), .rst_n(rst_n), .tick(tick), .btn_in(uio_in[0]), .pulse(load_p));


    button_cond #(.ACTIVE_LOW(BTN_ACTIVE_LOW)) btn_start (   // start button; raw signal on uio_in[1] to clean one-clock pulse start_p
        .clk(clk), .rst_n(rst_n), .tick(tick), .btn_in(uio_in[1]), .pulse(start_p));

    //  wires from mm_core to the display 
    wire [15:0] a_flat, b_flat;     // matrices A and B, four 4-bit elements each
    wire [35:0] c_flat;             // product matrix C, four 9-bit elements
    wire [3:0]  loaded;             // which rows have been loaded (display shows only those)
    wire        done;               // 1 when C is ready (display shows C)

    mm_core core (        // instantiates mm_core: stores matrices A and B from the switches and computes C = A x B
        .clk(clk), .rst_n(rst_n),
        .load_pulse(load_p), .start_pulse(start_p),
        .sw({ui_in[0], ui_in[1], ui_in[2], ui_in[3], ui_in[4], ui_in[5], ui_in[6], ui_in[7]}), // switch bits reversed; this makes switch 1 msb of value 1, and switch 5 msb of value 2
        .a_flat(a_flat), .b_flat(b_flat), .c_flat(c_flat),          // signals going to VGA (matrices A, B, C)
        .loaded(loaded), .done(done)                                // signals for the display: which rows to show, and when C is ready
    );
    // reads A, B and C from the core and drives the VGA pins on uo_out
    vga_display #(.PIPELINE(DISPLAY_PIPELINE)) display (  
        .clk(clk), .rst_n(rst_n),
        .a_flat(a_flat), .b_flat(b_flat), .c_flat(c_flat),
        .loaded(loaded), .done(done),
        .vga_out(uo_out)
    );

    assign uio_out = 8'h00;           // unused bidirectional output pins: set to 0 
    assign uio_oe  = 8'h00;           // all bidirectional pins are inputs

    wire _unused = &{ena, uio_in[7:2], 1'b0};  // combine unused inputs into one wire
endmodule
