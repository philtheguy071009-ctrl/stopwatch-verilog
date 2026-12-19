// stopwatch_top.v
// Main module: connects the buttons, stopwatch logic, display, and LEDs.
// Board: Tang Nano 9K, normally using its 27 MHz clock.
//
// S1 (btn_start): start or stop the stopwatch.
// S2 (btn_reset): lap while running; reset while stopped.
// led[0]: stopwatch running; led[1]: lap display; led[2]: heartbeat.

module stopwatch_top #(
    parameter integer CLK_HZ = 27000000,
    parameter BTN_ACTIVE_LOW = 0,
    parameter SEG_ACTIVE_LOW = 0,
    parameter DIGIT_ACTIVE_LOW = 0
)(
    input  wire       clk,
    input  wire       btn_start,
    input  wire       btn_reset,
    output wire [7:0] seg,
    output wire [5:0] digit,
    output wire [2:0] led
);

    // ---------------------------------------------------------------
    // 1. Make a short pulse every 10 milliseconds.
    // ---------------------------------------------------------------
    // There are 100 intervals of 10 ms in one second.
    localparam integer CLOCKS_PER_TICK = CLK_HZ / 100;

    // A 32-bit counter is used here to keep the example easy to read.
    // It counts from 0 to CLOCKS_PER_TICK - 1.
    reg [31:0] tick_counter = 0;
    reg tick = 1'b0;

    always @(posedge clk) begin
        if (tick_counter == CLOCKS_PER_TICK - 1) begin
            tick_counter <= 0;
            tick <= 1'b1;
        end else begin
            tick_counter <= tick_counter + 1'b1;
            tick <= 1'b0;
        end
    end

    // ---------------------------------------------------------------
    // 2. Make the heartbeat LED change state every half second.
    // ---------------------------------------------------------------
    // The tick signal arrives every 10 ms. 50 ticks make 500 ms.
    reg [5:0] heartbeat_counter = 0;
    reg heartbeat = 1'b0;

    always @(posedge clk) begin
        if (tick) begin
            if (heartbeat_counter == 49) begin
                heartbeat_counter <= 0;
                heartbeat <= ~heartbeat;
            end else begin
                heartbeat_counter <= heartbeat_counter + 1'b1;
            end
        end
    end

    // ---------------------------------------------------------------
    // 3. Clean up the two physical button signals.
    // ---------------------------------------------------------------
    wire start_button_pulse;
    wire reset_button_pulse;

    debounce #(
        .CLK_HZ(CLK_HZ),
        .ACTIVE_LOW(BTN_ACTIVE_LOW)
    ) u_db_start (
        .clk(clk),
        .btn_in(btn_start),
        .level(),
        .pulse(start_button_pulse)
    );

    debounce #(
        .CLK_HZ(CLK_HZ),
        .ACTIVE_LOW(BTN_ACTIVE_LOW)
    ) u_db_reset (
        .clk(clk),
        .btn_in(btn_reset),
        .level(),
        .pulse(reset_button_pulse)
    );

    // ---------------------------------------------------------------
    // 4. Connect the stopwatch counter and its control signals.
    // ---------------------------------------------------------------
    wire stopwatch_running;
    wire lap_display_active;
    wire [23:0] display_bcd;

    stopwatch_core u_core (
        .clk(clk),
        .tick(tick),
        .start_stop(start_button_pulse),
        .reset_lap(reset_button_pulse),
        .running(stopwatch_running),
        .lap(lap_display_active),
        .time_bcd(display_bcd)
    );

    // ---------------------------------------------------------------
    // 5. Connect the six-digit 7-segment display driver.
    // ---------------------------------------------------------------
    display_mux #(
        .CLK_HZ(CLK_HZ),
        .SEG_ACTIVE_LOW(SEG_ACTIVE_LOW),
        .DIGIT_ACTIVE_LOW(DIGIT_ACTIVE_LOW)
    ) u_disp (
        .clk(clk),
        .bcd(display_bcd),
        .seg(seg),
        .digit(digit)
    );

    // ---------------------------------------------------------------
    // 6. Drive the onboard LEDs.
    // The Tang Nano 9K onboard LEDs are active low:
    // a 0 turns an LED on, and a 1 turns it off.
    // ---------------------------------------------------------------
    assign led = ~{heartbeat, lap_display_active, stopwatch_running};

endmodule
