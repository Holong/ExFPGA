`timescale 1ns / 1ps

// Nexys4-DDR top: elapsed-time clock shown as HH.MM.SS on the right six
// 7-segment digits. Counts from power-up; BTNC (i_rst) resets to 00.00.00.
module seg7_timer_top #(
    parameter CLK_FREQ     = 100000000,  // i_xtal cycles per second
    parameter REFRESH_BITS = 17          // ~1.3 ms per digit at 100 MHz
) (
    input  wire       i_xtal,
    input  wire       i_rst,
    output wire [6:0] o_seg,
    output wire       o_dp,
    output wire [7:0] o_an
);

    // Synchronize the asynchronous push button to the clock domain.
    reg  [1:0] rst_sync;
    wire       rst = rst_sync[1];

    always @(posedge i_xtal)
        rst_sync <= {rst_sync[0], i_rst};

    wire       tick;
    wire [3:0] sec_ones, sec_tens, min_ones, min_tens, hour_ones, hour_tens;

    tick_gen #(
        .DIV (CLK_FREQ)
    ) u_tick_gen (
        .i_clk  (i_xtal),
        .i_rst  (rst),
        .o_tick (tick)
    );

    hms_counter u_hms_counter (
        .i_clk       (i_xtal),
        .i_rst       (rst),
        .i_tick      (tick),
        .o_sec_ones  (sec_ones),
        .o_sec_tens  (sec_tens),
        .o_min_ones  (min_ones),
        .o_min_tens  (min_tens),
        .o_hour_ones (hour_ones),
        .o_hour_tens (hour_tens)
    );

    seg7_display #(
        .REFRESH_BITS (REFRESH_BITS)
    ) u_seg7_display (
        .i_clk      (i_xtal),
        .i_rst      (rst),
        .i_digits   ({8'h00, hour_tens, hour_ones, min_tens, min_ones, sec_tens, sec_ones}),
        .i_digit_en (8'b0011_1111),
        .i_dp       (8'b0001_0100),  // after hour ones and minute ones: HH.MM.SS
        .o_seg      (o_seg),
        .o_dp       (o_dp),
        .o_an       (o_an)
    );

endmodule
