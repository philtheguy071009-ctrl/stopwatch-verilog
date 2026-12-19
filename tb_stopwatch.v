`timescale 1ns/1ps
// tb_stopwatch.v
// Testbench: simulates button presses and checks the stopwatch behavior.
// This file is for simulation only; it is not programmed into the FPGA.

module tb_stopwatch;

    // Use a slower clock in simulation to reduce the number of clock cycles.
    // The stopwatch still behaves as though this clock were its real clock.
    localparam integer CLK_HZ = 100000;

    reg clk = 0;
    reg btn_start = 0;
    reg btn_reset = 0;

    wire [7:0] seg;
    wire [5:0] digit;
    wire [2:0] led;

    // A 100 kHz clock has a 10 microsecond period.
    always #5000 clk = ~clk;

    // The complete stopwatch design being tested.
   stopwatch_top #(
    .CLK_HZ(CLK_HZ),
    .BTN_ACTIVE_LOW(0)
) dut (
        .clk(clk),
        .btn_start(btn_start),
        .btn_reset(btn_reset),
        .seg(seg),
        .digit(digit),
        .led(led)
    );

    integer errors = 0;
    integer measured_time;
    reg [23:0] frozen_time;

    // Convert the six BCD digits into a number of centiseconds.
    // This makes it easier to compare times in the tests.
    function integer time_in_centiseconds;
        input [23:0] bcd_time;
        begin
            time_in_centiseconds =
                  bcd_time[3:0]
                + 10    * bcd_time[7:4]
                + 100   * bcd_time[11:8]
                + 1000  * bcd_time[15:12]
                + 6000  * bcd_time[19:16]
                + 60000 * bcd_time[23:20];
        end
    endfunction

    // Hold the start button long enough for the 20 ms debouncer to accept it.
    task press_start_button;
        begin
            btn_start = 1'b1;
            repeat (2500) @(posedge clk);
            btn_start = 1'b0;
            repeat (2500) @(posedge clk);
        end
    endtask

    // Hold the reset/lap button long enough for the debouncer to accept it.
    task press_reset_button;
        begin
            btn_reset = 1'b1;
            repeat (2500) @(posedge clk);
            btn_reset = 1'b0;
            repeat (2500) @(posedge clk);
        end
    endtask

    // Print PASS or FAIL and remember any failed test.
    task check_test;
        input condition;
        input [8*80-1:0] test_name;
        begin
            if (condition) begin
                $display("PASS: %0s", test_name);
            end else begin
                $display("FAIL: %0s", test_name);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        $dumpfile("stopwatch.vcd");
        $dumpvars(0, tb_stopwatch);

        // Allow the design to settle, then check its initial time.
        repeat (10) @(posedge clk);
        check_test(dut.display_bcd == 24'd0, "starts at 00:00.00");

        // TEST 1: Start the stopwatch, let it count, and stop it.
        press_start_button;
        repeat (150000) @(posedge clk); // About 1.5 seconds.
        press_start_button;

        measured_time = time_in_centiseconds(dut.display_bcd);
        $display("Stopped at %0d.%02d seconds",
                 measured_time / 100, measured_time % 100);
        check_test(measured_time >= 150 && measured_time <= 160,
                   "start and stop count time");

        // TEST 2: The time must stay the same while stopped.
        repeat (20000) @(posedge clk); // Wait another 0.2 seconds.
        check_test(time_in_centiseconds(dut.display_bcd) == measured_time,
                   "time stays unchanged while stopped");

        // TEST 3: S2 resets the time when the stopwatch is stopped.
        press_reset_button;
        check_test(dut.display_bcd == 24'd0,
                   "reset clears the time while stopped");

        // TEST 4: Lap mode freezes the display, not the stopwatch counter.
        press_start_button;
        repeat (50000) @(posedge clk); // About 0.5 seconds.
        press_reset_button;             // Turn lap display on.

        frozen_time = dut.display_bcd;
        repeat (50000) @(posedge clk); // The real time continues counting.

        check_test(dut.display_bcd == frozen_time,
                   "lap display stays frozen");
        check_test(dut.lap_display_active == 1'b1,
                   "lap mode is active");

        press_reset_button; // Turn lap display off again.
        check_test(time_in_centiseconds(dut.display_bcd) >
                   time_in_centiseconds(frozen_time),
                   "live time appears again after lap mode");

        // TEST 5: Check the carry from 00:09.99 to 00:10.00.
        press_start_button; // Stop the stopwatch.
        press_reset_button; // Clear it while stopped.

        // Set the time to 00:09.99 while stopped.
        // These assignments are only for this simulation test.
        dut.u_core.seconds_ones = 4'd9;
        dut.u_core.centiseconds_tens = 4'd9;
        dut.u_core.centiseconds_ones = 4'd9;

        press_start_button;             // Start counting from 00:09.99.
        repeat (3000) @(posedge clk);   // Allow about 30 ms to pass.

        measured_time = time_in_centiseconds(dut.display_bcd);
        $display("Time after rollover test: %0d.%02d seconds",
                 measured_time / 100, measured_time % 100);
        check_test(measured_time >= 1000 && measured_time < 1010,
                   "9.99 seconds rolls over to 10 seconds");

        // Print the final result and stop the simulation.
        if (errors == 0) begin
            $display("ALL TESTS PASSED");
        end else begin
            $display("%0d TEST(S) FAILED", errors);
        end

        $finish;
    end

endmodule
