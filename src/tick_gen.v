// Slow tick shared by all button debouncers
// With a 25 MHz clock and TICK_BITS = 16 the
// tick period is 2^16 / 25 MHz = about 2.6 ms.

module tick_gen #(
    parameter TICK_BITS = 16      // counter size, which sets the tick rate 
) (
    input  wire clk,          // system clock 25 MHz
    input  wire rst_n,        // active low reset
    output wire tick          // one-clock pulse every 2^TICK_BITS clocks, to both debouncers
);
    reg [TICK_BITS-1:0] cnt;  // counter that sets the debounce tick rate: tick = 1 each time it wraps around

    always @(posedge clk) begin
        if (!rst_n) cnt <= {TICK_BITS{1'b0}};        // reset the counter
        else        cnt <= cnt + 1'b1;               // count up by 1 every rising edge of clock 
    end

    assign tick = &cnt;   // reduction AND; tick = 1 only when cnt is all 1s (once per wrap, every 2^16 clocks)

endmodule
