// display_mux.v
// Sends the six BCD digits to a multiplexed 7-segment display.
// Only one digit is switched on at a time, very quickly. The fast scan
// makes all six digits appear to be on at the same time.
//
// Segment output order: seg[7:0] = {decimal_point, g, f, e, d, c, b, a}
// digit[0] is the rightmost digit; digit[5] is the leftmost digit.

module display_mux #(
    parameter integer CLK_HZ = 27000000,
    parameter integer SCAN_HZ = 6000,
    parameter SEG_ACTIVE_LOW = 0,
    parameter DIGIT_ACTIVE_LOW = 0
)(
    input  wire        clk,
    input  wire [23:0] bcd,
    output wire [7:0]  seg,
    output wire [5:0]  digit
);

    // Number of FPGA clock cycles to wait before selecting the next digit.
    localparam integer RAW_SCAN_CYCLES = CLK_HZ / SCAN_HZ;
    localparam integer SCAN_CYCLES = (RAW_SCAN_CYCLES < 1) ? 1 : RAW_SCAN_CYCLES;

    reg [31:0] scan_counter = 0;
    reg [2:0] digit_number = 0;

    // ---------------------------------------------------------------
    // 1. Move from one display digit to the next.
    // ---------------------------------------------------------------
    always @(posedge clk) begin
        if (scan_counter == SCAN_CYCLES - 1) begin
            scan_counter <= 0;

            if (digit_number == 5) begin
                digit_number <= 0;
            end else begin
                digit_number <= digit_number + 1'b1;
            end
        end else begin
            scan_counter <= scan_counter + 1'b1;
        end
    end

    // ---------------------------------------------------------------
    // 2. Choose the BCD digit that should be displayed right now.
    // ---------------------------------------------------------------
    reg [3:0] selected_bcd_digit;

    always @(*) begin
        case (digit_number)
            0: selected_bcd_digit = bcd[3:0];
            1: selected_bcd_digit = bcd[7:4];
            2: selected_bcd_digit = bcd[11:8];
            3: selected_bcd_digit = bcd[15:12];
            4: selected_bcd_digit = bcd[19:16];
            5: selected_bcd_digit = bcd[23:20];
            default: selected_bcd_digit = 0;
        endcase
    end

    // ---------------------------------------------------------------
    // 3. Convert a number (0 to 9) into its 7-segment pattern.
    // A 1 means that the segment should be lit before polarity changes.
    // ---------------------------------------------------------------
    function [6:0] decode_7_segment;
        input [3:0] number;
        begin
            case (number)
                0: decode_7_segment = 7'b0111111;
                1: decode_7_segment = 7'b0000110;
                2: decode_7_segment = 7'b1011011;
                3: decode_7_segment = 7'b1001111;
                4: decode_7_segment = 7'b1100110;
                5: decode_7_segment = 7'b1101101;
                6: decode_7_segment = 7'b1111101;
                7: decode_7_segment = 7'b0000111;
                8: decode_7_segment = 7'b1111111;
                9: decode_7_segment = 7'b1101111;
                default: decode_7_segment = 7'b0000000;
            endcase
        end
    endfunction

    // The decimal points go after the minutes and seconds digits.
    // Those positions are digit_number 4 and digit_number 2.
    wire decimal_point_on;
    assign decimal_point_on = (digit_number == 2) || (digit_number == 4);

    // Combine the decimal point with the seven segment signals.
    wire [7:0] raw_segment_signals;
    assign raw_segment_signals = {decimal_point_on, decode_7_segment(selected_bcd_digit)};

    // Select exactly one of the six digits (one-hot selection).
    wire [5:0] raw_digit_select;
    assign raw_digit_select = 6'b000001 << digit_number;

    // Some displays turn on with 0 instead of 1. These parameters
    // allow the outputs to be inverted for those displays.
    assign seg = SEG_ACTIVE_LOW ? ~raw_segment_signals : raw_segment_signals;
    assign digit = DIGIT_ACTIVE_LOW ? ~raw_digit_select : raw_digit_select;

endmodule
