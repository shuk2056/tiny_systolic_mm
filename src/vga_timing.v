// 640x480 @ 60 Hz VGA timing. Needs a pixel clock of about 25.175 MHz
// (25 MHz works on most monitors). Both syncs are active low.
module vga_timing (
    input  wire       clk,       // pixel clock (25 MHz)
    input  wire       rst_n,     // active-low reset
    output reg  [9:0] hpos,      // horizontal position 0 to 799, visible when < 640
    output reg  [9:0] vpos,      // vertical position 0 to 524, visible when < 480
    output wire       hsync,     // active-low pulse at the end of each line
    output wire       vsync      // active-low pulse at the end of each frame
);  
    // horizontal timing, in pixel clocks per line 
    localparam H_VIS = 640, H_FP = 16, H_SYNC = 96, H_TOT = 800;  // H_VIS is visible pixels, H_FP is a pause of 16 clocks 
                                                                  // H_SYNC is the length of the sync pulse; H_TOT is total clocks per line 
    // vertical timing, in rows per frame 
    localparam V_VIS = 480, V_FP = 10, V_SYNC = 2,  V_TOT = 525;  // V_VIS is visible rows, V_FP is a pause of 10 rows 
                                                                  // V_SYNC is the length of the sync pulse; V_TOT is total rows per frame 

    always @(posedge clk) begin     // clocked block: advance the pixel position every clock 
        if (!rst_n) begin           // reset; start at top-left corner
            hpos <= 10'd0;          // zero hpos 
            vpos <= 10'd0;          // zero vpos 
        end 
        else if (hpos == H_TOT - 1) begin    // end of a row 
            hpos <= 10'd0;                   // back to the left edge 
            vpos <= (vpos == V_TOT - 1) ? 10'd0 : vpos + 10'd1;  // advance to the next row; when the last row is reached wrap back to the top row 
        end 
        else begin       // anywhere else in the row 
            hpos <= hpos + 10'd1;  // advance to the next pixel 
        end
    end
    assign hsync = ~((hpos >= H_VIS + H_FP) && (hpos < H_VIS + H_FP + H_SYNC)); // hsync is low (pulse is on) while hpos is 656-751
    assign vsync = ~((vpos >= V_VIS + V_FP) && (vpos < V_VIS + V_FP + V_SYNC)); // vsync is low (pulse is on) while vpos is 490-491
endmodule
