<!---

This file is used to generate your project datasheet. Please fill in the information below and delete any unused
sections.

You can also include images in this folder and reference them in the markdown. Each image must be less than
512 kb in size, and the combined size of all images must be less than 1 MB.
-->

## How it works

This project multiplies two 2x2 matrices, C = A x B, and shows the result on a VGA monitor.
The inputs are 4-bit unsigned integers (0 to 15), so each element of C is at most
15x15 + 15x15 = 450 and is stored in 9 bits.

The multiplication runs on a **2x2 output-stationary systolic array**: a grid of four
processing elements (PEs), one for each element of C. Each PE contains a multiplier, an adder
and an accumulator register. On each clock cycle it multiplies the A and B values it receives,
adds the product to its accumulator, and passes the A value to the PE on its right and the
B value to the PE below. Because neighbouring PEs pass values along, each element of A and B
enters the array once and is reused by every PE in its row or column.

A feeder sends the stored elements into the array with a skewed schedule: row 2 of A and
column 2 of B start one cycle later, so the matching A and B values reach each PE on the same
cycle. The whole product takes 4 clock cycles (plus one cycle to clear the accumulators),
compared with 8 cycles for a design with a single multiplier.

The design is made of these parts:

- **Input registers** store A and B (32 flip-flops), one row per LOAD press.
- **Controller** is a state machine (LOAD, CLEAR, RUN, DONE). It counts LOAD presses, keeps
  one "loaded" flag per row, zeroes the accumulators, and enables the array for 4 cycles.
- **Button conditioners** synchronize and debounce the two buttons and turn each press into
  a one-clock pulse.
- **VGA display** generates 640x480 at 60 Hz timing and draws `| A | x | B | = | C |` as white
  text with cyan brackets, using a 5x7 font. A and B rows appear as they are loaded and C
  appears when the multiplication is done. The binary results are converted to decimal digits
  with compare chains (no divider). The display logic is pipelined so it meets timing at 25 MHz.
  The designer's initials, "NS", are drawn in the bottom-right corner.

## How to test

Set the clock to 25 MHz (needed for the VGA timing) and reset the design.

The 8 input switches hold one row of a matrix: two 4-bit values. Switches 1-4 are the first
value and switches 5-8 are the second value, with switch 1 and switch 5 as the most
significant bits.

1. Set the switches to row 1 of A and press LOAD. The row appears on the screen.
2. Repeat for row 2 of A, row 1 of B and row 2 of B (four LOAD presses in total).
3. Press START. The product C appears on the screen.
4. Press LOAD again to enter new matrices, or START to recompute.

Example: A = [1 2; 3 4] and B = [5 6; 7 8].

| Press | Switches 1-8 | Row |
|-------|--------------|-----|
| LOAD  | 0001 0010    | A row 1 = 1, 2 |
| LOAD  | 0011 0100    | A row 2 = 3, 4 |
| LOAD  | 0101 0110    | B row 1 = 5, 6 |
| LOAD  | 0111 1000    | B row 2 = 7, 8 |
| START |              | C = [19 22; 43 50] |

Setting all switches to 1111 1111 for all four rows gives the largest result: every element of C is 450.

## External hardware

- **TinyVGA Pmod** on the output pins (`uo_out`), connected to a VGA monitor.
- **Button Pmod** (or two push buttons) on the bidirectional pins: LOAD on `uio[0]` and START
  on `uio[1]`. The buttons must read high (1) when pressed.
- The demo board's **DIP switches** on the input pins (`ui_in`).
