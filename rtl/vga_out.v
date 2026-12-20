`timescale 1ns / 1ps

// VGA output stage (docs/vga_spec.md §4 "출력").
// i_hsync / i_vsync / i_de come from vga_timing (cycle t). i_rgb is the
// palette read data for that pixel, which arrives two cycles later
// (frame buffer 1 + palette 1), so the timing signals are delayed by two
// registers to line up with it. A final register drives all outputs, so
// they can be packed into IOB flip-flops; the whole path from vga_timing
// to the pins is 3 cycles for sync and RGB alike.
// RGB is 0 whenever the delayed de is 0. Reset is asynchronous (the pixel
// clock is stopped while the MMCM is in reset) and forces RGB = 0 and both
// syncs to 0 (inactive; they are active-high). The delay registers are
// also cleared, so the first two cycles after release stay blank.
module vga_out (
    input  wire        i_clk,
    input  wire        i_rst,
    input  wire        i_hsync,
    input  wire        i_vsync,
    input  wire        i_de,
    input  wire [11:0] i_rgb,     // {R, G, B}, 2 cycles after i_de
    output reg  [3:0]  o_r,
    output reg  [3:0]  o_g,
    output reg  [3:0]  o_b,
    output reg         o_hsync,
    output reg         o_vsync
);

    reg [1:0] hsync_d, vsync_d, de_d;   // [1] lines up with i_rgb

    always @(posedge i_clk or posedge i_rst)
        if (i_rst) begin
            hsync_d <= 2'b00;
            vsync_d <= 2'b00;
            de_d    <= 2'b00;
            o_r     <= 4'd0;
            o_g     <= 4'd0;
            o_b     <= 4'd0;
            o_hsync <= 1'b0;
            o_vsync <= 1'b0;
        end else begin
            hsync_d <= {hsync_d[0], i_hsync};
            vsync_d <= {vsync_d[0], i_vsync};
            de_d    <= {de_d[0], i_de};
            {o_r, o_g, o_b} <= de_d[1] ? i_rgb : 12'd0;
            o_hsync <= hsync_d[1];
            o_vsync <= vsync_d[1];
        end

endmodule
