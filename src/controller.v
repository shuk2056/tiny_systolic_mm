// Controller: state machine with state register
// counts load presses, then sequences clear to run to done.
// In other words, this mod starts the computation, counts step so the feeder knows what to send, and ends/stops the computation.
// It does not compute anything; it tells the PEs when to compute
//   LOAD : each load pulse stores one row (cnt picks which). After four rows
//          are stored, "full" = 1 and a start pulse is accepted.
//   CLEAR: one cycle that zeroes the array.
//   RUN  : four cycles (step 0..3) while the feeder skews the inputs.
//   DONE : results held. A load pulse starts a new session (it stores row 0
//          of the new A). A start pulse recomputes.
// Controller states (stored in the 2-bit register "state"):
//
// State | What happens
// ------+-------------------------------------------------------------
// LOAD  | Waits for LOAD presses; each press stores one row of A or B.
//       | START is accepted only after all four rows are loaded.
// CLEAR | One cycle that zeroes the PE accumulators.
// RUN   | Four cycles (step 0-3): run = 1, so the feeder sends values
//       | and the array computes (en = run).
// DONE  | Result is held for the display. START recomputes;
//       | LOAD begins entering new matrices.

module controller (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       load_pulse,
    input  wire       start_pulse,
    output wire       load_en,
    output wire [1:0] load_row,
    output wire       clear,
    output wire       run,
    output reg  [1:0] step,
    output wire       done,
    output reg  [3:0] loaded     // bitmask format: one flag per stored row (A1, A2, B1, B2)
);
    localparam S_LOAD = 2'd0, S_CLEAR = 2'd1, S_RUN = 2'd2, S_DONE = 2'd3; //defines the four FSM state codes

    reg [1:0] state;             //stores the current state of the FSM
    reg [1:0] cnt;               // next row to load; wraps to 0 when full
    wire full = &loaded;         //creates 1 bit wire called full, which is 1 when all four rows are loaded (loaded == 4'b1111); reduction AND

    assign load_row = cnt;       //sends cnt to input_regs to say which row the next load press stores 
    assign load_en  = load_pulse && ((state == S_LOAD && !full) || state == S_DONE); // a row is stored only when a LOAD button press arrives 
    // at a moment when in load state and not all rows are loaded OR state is DONE (starts loading a new A)
    assign clear    = (state == S_CLEAR);  // clear is high only when state equals S_CLEAR (when the controller is in the CLEAR state)
    assign run      = (state == S_RUN);    // run is high only when state equals S_RUN (when the controller is in the RUN state)
    assign done     = (state == S_DONE);   // done is high only when state equals S_DONE (when the controller is in the DONE state)

    always @(posedge clk) begin
        if (!rst_n) begin
            //rst_n is active low reset; synchronous reset 
            state  <= S_LOAD;  //start in LOAD, waiting for the first row 
            cnt    <= 2'd0;    //next load press stores row 0 (A row 1)
            step   <= 2'd0;    //RUN step counter is cleared
            loaded <= 4'd0;    //loaded starts at 0000 this signal goes to VGA display (no rows shown)
        end else begin // reset is off; normal operation 
            case (state)
                S_LOAD: begin
                    if (load_pulse && !full) begin   // load button pressed and not all rows loaded 
                        loaded[cnt] <= 1'b1;         // mark this row as loaded
                        cnt         <= cnt + 2'd1;   // increase cnt by 1, wraps from 3 to 0
                    end 
                    else if (start_pulse && full) begin   // start button pressed and all rows loaded
                        state <= S_CLEAR;                 // go to CLEAR state on the next clk edge
                    end
                end
                S_CLEAR: begin        // in CLEAR state; clear = 1 zeroes the PE accumulators
                    step  <= 2'd0;    // start at step 0
                    state <= S_RUN;   // go to RUN state on the next clk edge
                end
                S_RUN: begin                               // in RUN state
                    step <= step + 2'd1;                    // count steps 0, 1, 2, 3 (tells the feeder what to send)
                    if (step == 2'd3) state <= S_DONE;      // transition to DONE at step==3 
                end
                S_DONE: begin                // in DONE state 
                    if (load_pulse) begin    // load button pressed
                        loaded <= 4'b0001;   // A row 1 is loaded (stored by load_en this cycle) 
                        cnt    <= 2'd1;      // set cnt to 1
                        state  <= S_LOAD;    // transition to LOAD state 
                    end 
                    else if (start_pulse) begin  // start button is pressed in DONE state: recomputes with same A, B 
                        state <= S_CLEAR;        // transition to CLEAR state and then to RUN 
                    end
                end
            endcase    // end of case statement 
        end
    end        // end of the clocked always block 
endmodule
