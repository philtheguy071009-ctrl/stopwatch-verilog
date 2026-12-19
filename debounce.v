    // debounce.v
// Turns a noisy physical button signal into a clean button-press pulse.
//
// A button can briefly switch between 0 and 1 when it is pressed.
// This module waits until the new state has stayed the same for a set
// amount of time before accepting it.

module debounce #(
    parameter integer CLK_HZ = 27000000,
    parameter integer DEBOUNCE_MS = 20,
    parameter ACTIVE_LOW = 0
)(
    input  wire clk,
    input  wire btn_in,
    output wire level,  // 1 while the cleaned-up button is pressed
    output wire pulse   // 1 for one clock cycle when a press is accepted
);

    // Number of clock cycles that make up the debounce waiting period.
    localparam integer DEBOUNCE_CYCLES = (CLK_HZ / 1000) * DEBOUNCE_MS;

    // Convert the button signal so that 1 always means "pressed".
    // Some buttons output 0 when pressed; those need to be inverted.
    wire button_pressed = ACTIVE_LOW ? ~btn_in : btn_in;

    // ---------------------------------------------------------------
    // 1. Synchronize the physical button signal to the FPGA clock.
    // ---------------------------------------------------------------
    // The button is not timed by the FPGA clock. Two registers help
    // reduce the chance of an unstable signal spreading into the design.
    reg button_sync_1 = 1'b0;
    reg button_sync_2 = 1'b0;

    // ---------------------------------------------------------------
    // 2. Wait for the button input to remain stable.
    // ---------------------------------------------------------------
    reg [31:0] stable_counter = 0;
    reg stable_button = 1'b0;

    // Remember the previous stable state so that we can detect a new press.
    reg previous_stable_button = 1'b0;

    always @(posedge clk) begin
        // Synchronizer: the input passes through the two registers.
        button_sync_1 <= button_pressed;
        button_sync_2 <= button_sync_1;

        // If the input matches the accepted state, there is nothing to
        // debounce, so start the waiting counter again from zero.
        if (button_sync_2 == stable_button) begin
            stable_counter <= 0;
        end else begin
            // The input is different. Wait until it has stayed different
            // for the full debounce period before accepting the change.
            if (stable_counter >= DEBOUNCE_CYCLES - 1) begin
                stable_button <= button_sync_2;
                stable_counter <= 0;
            end else begin
                stable_counter <= stable_counter + 1'b1;
            end
        end

        // Save the previous accepted state for press-edge detection.
        previous_stable_button <= stable_button;
    end

    // A press pulse occurs only when the stable state changes from 0 to 1.
    // Holding the button down does not create extra pulses.
    assign level = stable_button;
    assign pulse = stable_button & ~previous_stable_button;

endmodule
