`timescale 1ns / 1ps

// Demo writer for the 320x180 frame buffer (docs/vga_spec.md §4 "데모").
// Same write timing as test_pattern_writer, so the two start on the same
// clock: on every 2nd rising edge of i_vblank it writes the whole frame,
// one pixel per clock in raster order, 57,600 consecutive cycles with o_we
// high, o_addr = y*320 + x. Pixel values are palette indices:
//   outermost pixel ring : 8'hFF (white border)
//   inside               : (x + y + frame)[7:0], a diagonal colour ramp
//                          that moves by one step per written frame
// frame is an 8-bit count of completed frame writes (0 after reset).
// i_vblank must already be synchronized to i_clk (vga_core o_vblank).
// Reset is synchronous (i_clk always runs). vb_prev resets to 1 so a reset
// released in the middle of vblank does not count as a rising edge.
module demo_writer (
    input  wire        i_clk,
    input  wire        i_rst,
    input  wire        i_vblank,
    output reg         o_we,
    output reg  [15:0] o_addr,
    output reg  [7:0]  o_data
);

    localparam FB_W = 320;
    localparam FB_H = 180;

    reg       vb_prev;
    reg       odd;          // 1 after an odd number of vblank rises
    reg       busy;
    reg [8:0] x;
    reg [7:0] y;
    reg [7:0] frame;
    reg [15:0] addr;

    wire vb_rise = i_vblank & ~vb_prev;
    wire x_last  = (x == FB_W - 1);
    wire y_last  = (y == FB_H - 1);
    wire border  = (x == 0) || x_last || (y == 0) || y_last;

    always @(posedge i_clk)
        if (i_rst) begin
            vb_prev <= 1'b1;
            odd     <= 1'b0;
            busy    <= 1'b0;
            x       <= 9'd0;
            y       <= 8'd0;
            frame   <= 8'd0;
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
                addr <= 16'd0;
            end

            o_we <= busy;
            if (busy) begin
                o_addr <= addr;
                o_data <= border ? 8'hFF : x[7:0] + y + frame;
                addr   <= addr + 16'd1;
                if (x_last) begin
                    x <= 9'd0;
                    y <= y + 8'd1;
                    if (y_last) begin
                        busy  <= 1'b0;
                        frame <= frame + 8'd1;
                    end
                end else
                    x <= x + 9'd1;
            end
        end

endmodule
