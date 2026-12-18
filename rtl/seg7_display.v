`timescale 1ns / 1ps

// Time-multiplexed driver for the 8-digit common-anode 7-segment display.
// Digit 0 is the rightmost. Segment, DP and anode outputs are active-low.
// Each digit is lit for 2^(REFRESH_BITS-3) clock cycles in turn.
module seg7_display #(
    parameter REFRESH_BITS = 17
) (
    input  wire        i_clk,
    input  wire        i_rst,
    input  wire [31:0] i_digits,    // 8 BCD digits, i_digits[3:0] = digit 0
    input  wire [7:0]  i_digit_en,  // 1 = digit lit
    input  wire [7:0]  i_dp,        // 1 = decimal point lit
    output reg  [6:0]  o_seg,       // {g, f, e, d, c, b, a}
    output reg         o_dp,
    output reg  [7:0]  o_an
);

    // BCD -> segments {g, f, e, d, c, b, a}, active-low. Non-BCD values blank.
    function [6:0] decode;
        input [3:0] bcd;
        begin
            case (bcd)
                4'd0:    decode = 7'b1000000;
                4'd1:    decode = 7'b1111001;
                4'd2:    decode = 7'b0100100;
                4'd3:    decode = 7'b0110000;
                4'd4:    decode = 7'b0011001;
                4'd5:    decode = 7'b0010010;
                4'd6:    decode = 7'b0000010;
                4'd7:    decode = 7'b1111000;
                4'd8:    decode = 7'b0000000;
                4'd9:    decode = 7'b0010000;
                default: decode = 7'b1111111;
            endcase
        end
    endfunction

    reg  [REFRESH_BITS-1:0] refresh;
    wire [2:0]              sel = refresh[REFRESH_BITS-1 -: 3];

    always @(posedge i_clk) begin
        if (i_rst) begin
            refresh <= {REFRESH_BITS{1'b0}};
            o_seg   <= 7'b1111111;
            o_dp    <= 1'b1;
            o_an    <= 8'hFF;
        end else begin
            refresh <= refresh + 1'b1;
            o_seg   <= decode(i_digits[sel*4 +: 4]);
            o_dp    <= ~i_dp[sel];
            o_an    <= i_digit_en[sel] ? ~(8'b1 << sel) : 8'hFF;
        end
    end

endmodule
