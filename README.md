# Verilog Stopwatch (Tang Nano 9K)

A six-digit stopwatch written in Verilog-2005. It displays `MM:SS.cc` (`00:00.00` to `99:59.99`) and updates every 10 milliseconds.

The design is split into small modules, each with one job. It targets the Tang Nano 9K FPGA (27 MHz clock) and is verified in simulation with Icarus Verilog.

## Status
* Verified in Icarus Verilog simulation (all tests pass).
* Simulation-only verification so far (not yet tested on physical hardware).

## How this was made
I used AI (Claude) as a learning aid to help draft the initial Verilog modules and testbenches, then reviewed the code line-by-line to understand the hardware behavior. I handled all compilation, simulation, and verification in Icarus Verilog and GTKWave, independently reproducing an edge-case button bug in the waveforms and implementing the fix.

## Features
* **S1 (`btn_start`)** starts and stops the stopwatch.
* While running, **S2 (`btn_reset`)** freezes and unfreezes the display (lap mode) while the stopwatch keeps counting underneath.
* While stopped, **S2 (`btn_reset`)** clears the time to `00:00.00`.
* If both buttons are pressed at the exact same moment, start/stop takes priority and S2 is ignored.
* Buttons are synchronized and debounced (`20 ms`).
* Six-digit multiplexed 7-segment driver with decimal points (`MM.SS.cc`).
* Three onboard LEDs show running status, lap mode, and a 1 Hz heartbeat.

## Files

| File | What it does |
|---|---|
| `stopwatch_top.v` | Connects all modules and creates the 10 ms timing pulse. |
| `debounce.v` | Synchronizes a button and filters contact bounce. |
| `stopwatch_core.v` | Counts the time and handles start, stop, lap, and reset. |
| `display_mux.v` | Converts each BCD digit to 7-segment signals and scans the six digits. |
| `tb_stopwatch.v` | Testbench: start, stop, hold, reset, lap, and a rollover from 9.99 s. |
| `tb_both_buttons.v` | Small testbench that reproduces Bug 1 (both buttons pressed together). |
| `tang_nano_9k.cst` | Pin constraints for the Tang Nano 9K. |
| `images/` | Terminal and waveform screenshots for the debugging log. |

## Time representation
The time is stored as six BCD digits (4 bits each):

| Bits in `time_bcd` | Digit |
|---|---|
| `[23:20]` | Minutes tens |
| `[19:16]` | Minutes ones |
| `[15:12]` | Seconds tens (0 to 5) |
| `[11:8]` | Seconds ones |
| `[7:4]` | Centiseconds tens |
| `[3:0]` | Centiseconds ones |

For example, `00:12.34` is stored as the digits `0`, `0`, `1`, `2`, `3`, `4`.

## Clock settings
The default clock is 27 MHz (`CLK_HZ = 27000000`). Everything is derived from it:
* Stopwatch update: every 10 ms (`CLK_HZ / 100` cycles).
* Button debounce: 20 ms.
* Display scan: 6,000 digit selections per second (about 1,000 refreshes per second per digit).
  
### Buttons on the Tang Nano 9K

The board's buttons are believed to read 0 when pressed, so `BTN_ACTIVE_LOW` defaults to 1 and the `.cst` uses pull-ups. This has not yet been tested on a physical board. The S1/S2 labels for pins 3 and 4 are also unconfirmed.

To use another clock, change `CLK_HZ` in `stopwatch_top.v`.

The beginner-friendly counter declarations use 32-bit counters to make the code easier to read. This is simple but uses more flip-flops than counters sized to the minimum required bit width.

## Run the simulation (Icarus Verilog)
Install Icarus Verilog, then run these commands in the folder with the files.

### Main test
```sh
iverilog -g2005 -o sim.out debounce.v stopwatch_core.v display_mux.v stopwatch_top.v tb_stopwatch.v
vvp sim.out
```

Expected output:
```text
PASS: starts at 00:00.00
Stopped at 1.55 seconds
PASS: start and stop count time
PASS: time stays unchanged while stopped
PASS: reset clears the time while stopped
PASS: lap display stays frozen
PASS: lap mode is active
PASS: live time appears again after lap mode
Time after rollover test: 10.05 seconds
PASS: 9.99 seconds rolls over to 10 seconds
ALL TESTS PASSED
```

### Both-buttons test (Bug 1)
```sh
iverilog -g2005 -o sim_both.out debounce.v stopwatch_core.v display_mux.v stopwatch_top.v tb_both_buttons.v
vvp sim_both.out
```

Expected output:
```text
after start        : running=1 lap=0
after both buttons : running=0 lap=0
PASS: stopped and lap view is off
```

### View a waveform
```sh
gtkwave both_buttons.vcd
```
The main test writes `stopwatch.vcd`, which opens the same way.

## Debugging log

### Bug 1: Lap mode stuck on after pressing both buttons together
* **Symptom:** After pressing S1 and S2 together while the stopwatch was running, it stopped, but the lap LED stayed on.
* **How found:** With AI guidance on edge-case testing, I wrote a small testbench (`tb_both_buttons.v`) that presses both buttons in the same clock cycle. I ran it in Icarus Verilog, reproduced the failure, and viewed the waveform in GTKWave to create a before/after comparison of the waveforms.
* **Cause:** When both buttons arrive in the same clock cycle, both `if` blocks in `stopwatch_core.v` execute. The start/stop block sets `lap <= 0`, then the S2 block sets `lap <= ~lap`, and the later assignment wins.
* **Fix:** Changed line 113 in `stopwatch_core.v` from `if (reset_lap) begin` to `if (reset_lap && !start_stop) begin`, so start/stop takes priority and the simultaneous lap press is ignored.
* **Verified:** The test fails before the fix (`FAIL: lap view stuck on after stop`) and passes after (`PASS: stopped and lap view is off`).

| | Before the fix | After the fix |
|---|---|---|
| **Terminal** | ![Terminal before fix](images/terminal_before.png) | ![Terminal after fix](images/terminal_after.png) |
| **Waveform** | ![Waveform before fix](images/waveform_before.png) | ![Waveform after fix](images/waveform_after.png) |

In the full pre-fix waveform (`0–404 ms`), both buttons go low together at about `352 ms`. At about `372 ms` (`20 ms` later, after the debounce delay), `running_led` drops while `lap_led` rises at the same moment (`led[2:0]` becomes `101`). In the zoomed-in post-fix waveform (`352–404 ms`), `running_led` drops at `~372 ms` while `lap_led` stays flat at `0` (`led[2:0]` becomes `111`).

### Lesson
The original testbench passed even with this bug because it never pressed both buttons at once. A test only checks what it was written to check, so edge-case bugs can hide until a targeted test is written for them.
