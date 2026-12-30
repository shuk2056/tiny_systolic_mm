// Button conditioner: 2-flop synchronizer, debounce, and one-clock pulse on
// each press. The input must differ from the stable value for 4 consecutive
// ticks before the stable value changes.
module button_cond #(
    parameter ACTIVE_LOW = 0     // 0 = button reads 1 when pressed (active-high)
) (
    input  wire clk,
    input  wire rst_n,
    input  wire tick,            // slow tick from tick_gen
    input  wire btn_in,          // raw, asynchronous
    output wire pulse            // high for one clk on each press
);
    wire btn = ACTIVE_LOW ? ~btn_in : btn_in;   // when ACTIVE_LOW = 1 invert btn_in, otherwise do not invert btn_in

    reg s0, s1;                  // 2-flop synchronizer: s1 is the button, synced to clk
    reg stable, stable_d;        // stable = debounced button value; stable_d = stable delayed one clock (edge detector)
    reg [1:0] cnt;               // debounce counter: ticks in a row that s1 has differed from stable (0-3)

    always @(posedge clk) begin    // clocked always block for synchronizer, debouncer, and edge detector
        if (!rst_n) begin          // active low reset
            s0 <= 1'b0; s1 <= 1'b0;     // synchronizer, button not pressed 
            stable <= 1'b0; stable_d <= 1'b0;      // debounced value, button not pressed
            cnt <= 2'd0;                           // debounce counter cleared 
        end else begin                             // normal operation 
            s0 <= btn;                      // btn assigned to s0; synch stage 1
            s1 <= s0;                       // s0 assigned to s1; synch stage 2, s1 is ready for use
            stable_d <= stable;             // remember last clock's stable value (for the edge detector)
            if (tick) begin                 // debounce: check only on each slow tick (about every 2.6 ms)
                if (s1 == stable) begin     // button matches the debounced value: no change
                    cnt <= 2'd0;            // reset cnt
                end 
                else if (cnt == 2'd3) begin  // the button is different and has been for 3 ticks already
                    stable <= s1;            // accept the change; the press (or release) now counts
                    cnt    <= 2'd0;          // reset cnt
                end else begin               // the button is different, for less than 3 ticks 
                    cnt <= cnt + 2'd1;       // increase cnt by 1
                end
            end
        end
    end

    assign pulse = stable & ~stable_d;   // pulse is 1 when stable = 1 and stable_d is 0 (one clock per press); rising edge detector
endmodule
