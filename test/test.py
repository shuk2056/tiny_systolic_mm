# SPDX-FileCopyrightText: © 2024 Tiny Tapeout
# SPDX-License-Identifier: Apache-2.0
#
# Tests for the 2x2 systolic matrix multiplier with VGA output.
#
# test_vga_sync          runs in both the RTL test and the gate-level test:
#                        checks the VGA horizontal sync timing on the output pins.
# test_matrix_multiply   runs in the RTL test only: loads matrices with the
#                        switches and buttons and checks the product. (The
#                        gate-level netlist has the full debounce time built in,
#                        which would make button presses far too slow to simulate.)

import random

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles

HSYNC_BIT = 7          # uo_out[7] = hsync (active low)
VSYNC_BIT = 3          # uo_out[3] = vsync (active low)
LOAD_BIT = 0           # uio_in[0] = LOAD button
START_BIT = 1          # uio_in[1] = START button


async def start_and_reset(dut):
    """Start a 25 MHz clock (40 ns period) and reset the design."""
    clock = Clock(dut.clk, 40, unit="ns")
    cocotb.start_soon(clock.start())
    dut.ena.value = 1
    dut.ui_in.value = 0
    dut.uio_in.value = 0
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, 10)
    dut.rst_n.value = 1
    await ClockCycles(dut.clk, 5)


def bit(signal, n):
    """Read one bit of an output. Reads only that bit, so unknown (X) values on
    the other bits don't matter: in the gate-level test, registers without a
    reset (such as the color pipeline) start as X until they are first loaded."""
    b = signal.value[n]
    assert b.is_resolvable, f"bit {n} of {signal._name} is {b} (not 0 or 1)"
    return int(b)


@cocotb.test()
async def test_vga_sync(dut):
    """hsync: a 96-clock low pulse once every 800 clocks (640x480 VGA timing)."""
    await start_and_reset(dut)

    # Record the clock count of each falling edge of hsync, and each pulse width.
    falls, widths = [], []
    prev = 1
    low_start = None
    for cycle in range(3000):
        await ClockCycles(dut.clk, 1)
        h = bit(dut.uo_out, HSYNC_BIT)
        if prev == 1 and h == 0:
            falls.append(cycle)
            low_start = cycle
        if prev == 0 and h == 1 and low_start is not None:
            widths.append(cycle - low_start)
        prev = h

    dut._log.info(f"hsync falling edges at clocks {falls}, pulse widths {widths}")
    assert len(falls) >= 3, "expected at least 3 hsync pulses in 3000 clocks"
    periods = [b - a for a, b in zip(falls, falls[1:])]
    assert all(p == 800 for p in periods), f"hsync period should be 800 clocks, got {periods}"
    assert all(w == 96 for w in widths), f"hsync pulse should be 96 clocks, got {widths}"

    # vsync should stay high (inactive) during the first lines after reset
    assert bit(dut.uo_out, VSYNC_BIT) == 1, "vsync should be high near the top of the frame"

    # All bidirectional pins must be inputs (uio_oe = 0)
    assert int(dut.uio_oe.value) == 0, "uio_oe should be 0 (all bidirectional pins are inputs)"


async def press(dut, button):
    """Press and release a button, holding it long enough for the debouncer."""
    dut.uio_in.value = 1 << button
    await ClockCycles(dut.clk, 200)
    dut.uio_in.value = 0
    await ClockCycles(dut.clk, 200)


def switch_value(v1, v2):
    """Switch setting for one row. The board wires switch 1 to ui_in[0], and the
    design reverses the bits, so send {v1, v2} with its 8 bits reversed."""
    sw = (v1 << 4) | v2
    return int(f"{sw:08b}"[::-1], 2)


async def multiply(dut, a, b):
    """Load A and B row by row with LOAD, press START, return C read from the core."""
    for v1, v2 in (a[0], a[1], b[0], b[1]):
        dut.ui_in.value = switch_value(v1, v2)
        await ClockCycles(dut.clk, 4)
        await press(dut, LOAD_BIT)
    await press(dut, START_BIT)

    c = int(dut.user_project.core.c_flat.value)   # {c11, c12, c21, c22}, 9 bits each
    return [[(c >> 27) & 0x1FF, (c >> 18) & 0x1FF],
            [(c >> 9) & 0x1FF, c & 0x1FF]]


def expected(a, b):
    return [[a[i][0] * b[0][j] + a[i][1] * b[1][j] for j in range(2)] for i in range(2)]


@cocotb.test()
async def test_matrix_multiply(dut):
    """Load matrices through the switches and buttons and check C = A x B."""
    if int(dut.is_gl.value) == 1:
        dut._log.info("Gate-level run: skipping (button debounce too slow to simulate)")
        return

    await start_and_reset(dut)

    cases = [
        ([[1, 2], [3, 4]], [[5, 6], [7, 8]]),            # C = [19 22; 43 50]
        ([[15, 15], [15, 15]], [[15, 15], [15, 15]]),    # every element 450 (maximum)
        ([[0, 0], [0, 0]], [[9, 8], [7, 6]]),            # zeros
        ([[1, 0], [0, 1]], [[9, 8], [7, 6]]),            # identity times B
        ([[12, 7], [3, 15]], [[9, 14], [5, 11]]),        # C = [143 245; 102 207]
    ]
    rng = random.Random(1234)
    for _ in range(5):
        cases.append(([[rng.randint(0, 15) for _ in range(2)] for _ in range(2)],
                      [[rng.randint(0, 15) for _ in range(2)] for _ in range(2)]))

    for a, b in cases:
        c = await multiply(dut, a, b)
        dut._log.info(f"A={a} B={b} -> C={c}")
        assert c == expected(a, b), f"A={a} B={b}: got {c}, expected {expected(a, b)}"
