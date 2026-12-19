`timescale 1ns/1ps
// tb_both_buttons.v - tiny testbench that reproduces the "both buttons pressed together" bug.
//
// Uses only the top-level ports, so it works with any version of the design.
// Run on the BUGGY stopwatch_core.v: prints FAIL (lap LED stays on after the stop).
// Run on the FIXED stopwatch_core.v: prints PASS.
//
//   iverilog -g2005 -o sim_both.out debounce.v stopwatch_core.v display_mux.v stopwatch_top.v tb_both_buttons.v
//   vvp sim_both.out
//   gtkwave both_buttons.vcd

module tb_both_buttons;
    localparam integer CLK_HZ = 100_000;      // slow clock: 10 ms = 1000 cycles

    reg  clk = 0;
    reg  btn_start = 1'b1;                    // buttons are active-low: 1 = not pressed
    reg  btn_reset = 1'b1;
    wire [7:0] seg;
    wire [5:0] digit;
    wire [2:0] led;                           // LEDs are active-low: 0 = on

    wire running_led = ~led[0];
    wire lap_led     = ~led[1];

    always #5000 clk = ~clk;                  // 100 kHz

    stopwatch_top #(
        .CLK_HZ(CLK_HZ),
        .BTN_ACTIVE_LOW(1)
    ) dut (
        .clk(clk), .btn_start(btn_start), .btn_reset(btn_reset),
        .seg(seg), .digit(digit), .led(led)
    );

    initial begin
        $dumpfile("both_buttons.vcd");
        $dumpvars(0, tb_both_buttons);

        repeat (10) @(posedge clk);

        // 1) start the stopwatch (S1)
        btn_start = 1'b0; repeat (2600) @(posedge clk);
        btn_start = 1'b1; repeat (2600) @(posedge clk);
        $display("after start        : running=%b lap=%b", running_led, lap_led);

        // 2) let it run for 0.3 s
        repeat (30_000) @(posedge clk);

        // 3) press S1 and S2 in the same clock cycle
        btn_start = 1'b0; btn_reset = 1'b0; repeat (2600) @(posedge clk);
        btn_start = 1'b1; btn_reset = 1'b1; repeat (2600) @(posedge clk);
        $display("after both buttons : running=%b lap=%b", running_led, lap_led);

        // expected: stopped, and NOT stuck in lap view
        if (!running_led && !lap_led) $display("PASS: stopped and lap view is off");
        else                          $display("FAIL: lap view stuck on after stop");

        $finish;
    end
endmodule
