// stopwatch_core.v
// This module contains the stopwatch itself.
// It counts time in 10 millisecond steps and stores each decimal digit
// separately using BCD (Binary-Coded Decimal).
// Display format: MM:SS.cc

module stopwatch_core (
    input  wire        clk,
    input  wire        tick,        // One-clock pulse every 10 ms
    input  wire        start_stop,  // One-clock pulse from the S1 button
    input  wire        reset_lap,   // One-clock pulse from the S2 button
    output reg         running = 1'b0,
    output reg         lap = 1'b0,
    output wire [23:0] time_bcd
);

    // ---------------------------------------------------------------
    // 1. Store the six digits of the time.
    // ---------------------------------------------------------------
    // Each register stores one decimal digit (0 to 9), except
    // seconds_tens, which only goes from 0 to 5.
    reg [3:0] centiseconds_ones = 0;
    reg [3:0] centiseconds_tens = 0;
    reg [3:0] seconds_ones = 0;
    reg [3:0] seconds_tens = 0;
    reg [3:0] minutes_ones = 0;
    reg [3:0] minutes_tens = 0;

    // Save a copy of the time when the user enters lap-display mode.
    reg [23:0] lap_snapshot = 0;

    // Join the six digits together into one 24-bit BCD value.
    // The leftmost digit is stored in the highest four bits.
    wire [23:0] current_time = {
        minutes_tens,
        minutes_ones,
        seconds_tens,
        seconds_ones,
        centiseconds_tens,
        centiseconds_ones
    };

    // Show the saved lap time when lap=1; otherwise show live time.
    assign time_bcd = lap ? lap_snapshot : current_time;

    // ---------------------------------------------------------------
    // 2. Update the time and respond to the buttons.
    // ---------------------------------------------------------------
    always @(posedge clk) begin

        // COUNTING:
        // Only add 1 centisecond when the stopwatch is running and
        // the 10 ms tick arrives.
        if (tick && running) begin

            // Centiseconds ones digit.
            if (centiseconds_ones == 9) begin
                centiseconds_ones <= 0;

                // Centiseconds tens digit.
                if (centiseconds_tens == 9) begin
                    centiseconds_tens <= 0;

                    // Seconds ones digit.
                    if (seconds_ones == 9) begin
                        seconds_ones <= 0;

                        // Seconds tens only counts from 0 to 5.
                        if (seconds_tens == 5) begin
                            seconds_tens <= 0;

                            // Minutes ones digit.
                            if (minutes_ones == 9) begin
                                minutes_ones <= 0;

                                // Minutes tens digit.
                                if (minutes_tens == 9) begin
                                    minutes_tens <= 0;
                                end else begin
                                    minutes_tens <= minutes_tens + 1'b1;
                                end
                            end else begin
                                minutes_ones <= minutes_ones + 1'b1;
                            end
                        end else begin
                            seconds_tens <= seconds_tens + 1'b1;
                        end
                    end else begin
                        seconds_ones <= seconds_ones + 1'b1;
                    end
                end else begin
                    centiseconds_tens <= centiseconds_tens + 1'b1;
                end
            end else begin
                centiseconds_ones <= centiseconds_ones + 1'b1;
            end
        end

        // START / STOP:
        // Each press changes running from 0 to 1, or from 1 to 0.
        if (start_stop) begin
            running <= ~running;

            // When stopping, leave lap mode and show the real time.
            if (running == 1'b1) begin
                lap <= 1'b0;
            end
        end

        // S2 BUTTON:
        // If the stopwatch is running, S2 toggles lap display mode.
        // If the stopwatch is stopped, S2 clears all six time digits.
        if (reset_lap && !start_stop) begin
            if (running == 1'b1) begin
                // Toggle between live display and frozen lap display.
                lap <= ~lap;

                // Capture the current time only when entering lap mode.
                if (lap == 1'b0) begin
                    lap_snapshot <= current_time;
                end
            end else begin
                // Reset all six digits to 00:00.00.
                centiseconds_ones <= 0;
                centiseconds_tens <= 0;
                seconds_ones <= 0;
                seconds_tens <= 0;
                minutes_ones <= 0;
                minutes_tens <= 0;
                lap <= 1'b0;
            end
        end
    end

endmodule
