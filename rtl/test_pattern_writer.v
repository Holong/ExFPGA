`timescale 1ns / 1ps

// Colour-bar test pattern writer for the 320x180 frame buffer
// (docs/vga_spec.md §4 "컬러바 테스트 패턴", write timing as "데모").
// On every 2nd rising edge of i_vblank it writes the whole frame, one pixel
// per clock in raster order: 57,600 consecutive cycles with o_we high,
// o_addr = y*320 + x. Pixel values are palette indices:
//   outermost pixel ring : 8'hFF (white border)
//   inside               : 8 vertical bars, 40 px wide, from the left
//                          FF FC 1F 1C E3 E0 03 00
//                          (white yellow cyan green magenta red blue black)
// i_vblank must already be synchronized to i_clk (vga_core o_vblank).
// Reset is synchronous (i_clk always runs). vb_prev resets to 1 so a reset
// released in the middle of vblank does not count as a rising edge.
module test_pattern_writer (
    input  wire        i_clk,
    input  wire        i_rst,
    input  wire        i_vblank,
    output reg         o_we,
    output reg  [15:0] o_addr,
    output reg  [7:0]  o_data
);

    localparam FB_W = 320;
    localparam FB_H = 180;
    localparam BAR_W = 40;

    reg       vb_prev;
    reg       odd;          // 1 after an odd number of vblank rises
    reg       busy;
    reg [8:0] x;
    reg [7:0] y;
    reg [5:0] bx;           // 0..39 inside the current bar
    reg [2:0] bar;          // 0..7, left to right
    reg [15:0] addr;

    wire vb_rise = i_vblank & ~vb_prev;
    wire x_last  = (x == FB_W - 1);
    wire y_last  = (y == FB_H - 1);
    wire border  = (x == 0) || x_last || (y == 0) || y_last;

    reg [7:0] bar_color;
    always @(*)
        case (bar)
            3'd0: bar_color = 8'hFF;   // white
            3'd1: bar_color = 8'hFC;   // yellow
            3'd2: bar_color = 8'h1F;   // cyan
            3'd3: bar_color = 8'h1C;   // green
            3'd4: bar_color = 8'hE3;   // magenta
            3'd5: bar_color = 8'hE0;   // red
            3'd6: bar_color = 8'h03;   // blue
            default: bar_color = 8'h00; // black
        endcase

    always @(posedge i_clk)
        if (i_rst) begin
            vb_prev <= 1'b1;
            odd     <= 1'b0;
            busy    <= 1'b0;
            x       <= 9'd0;
            y       <= 8'd0;
            bx      <= 6'd0;
            bar     <= 3'd0;
            addr    <= 16'd0;
            o_we    <= 1'b0;
            o_addr  <= 16'd0;
            o_data  <= 8'd0;
        end else begin
            vb_prev <= i_vblank;
            if (vb_rise)
                odd <= ~odd;

            // start on the 2nd, 4th, ... rise
            if (!busy && vb_rise && odd) begin
                busy <= 1'b1;
                x    <= 9'd0;
                y    <= 8'd0;
                bx   <= 6'd0;
                bar  <= 3'd0;
                addr <= 16'd0;
            end

            o_we <= busy;
            if (busy) begin
                o_addr <= addr;
                o_data <= border ? 8'hFF : bar_color;
                addr   <= addr + 16'd1;
                if (x_last) begin
                    x   <= 9'd0;
                    bx  <= 6'd0;
                    bar <= 3'd0;
                    y   <= y + 8'd1;
                    if (y_last)
                        busy <= 1'b0;
                end else begin
                    x <= x + 9'd1;
                    if (bx == BAR_W - 1) begin
                        bx  <= 6'd0;
                        bar <= bar + 3'd1;
                    end else
                        bx <= bx + 6'd1;
                end
            end
        end

endmodule
