`timescale 1ns / 1ps

// Interim board test for the VGA clock, reset and timing blocks (not part of
// docs/vga_spec.md). Drives 1280x720@60Hz with eight 160-pixel colour bars
// (white, yellow, cyan, green, magenta, red, blue, black) generated straight
// from h_cnt, a 1-pixel white border on the left and right edges, and an
// 8-line colour "crop ruler" on the top and bottom edges (see below).
// RGB is 0 outside de and during reset; HSync = 0 and VSync = 0 in reset.
module vga_timing_test_top (
    input  wire       i_xtal,     // 100 MHz
    input  wire       i_rst,      // BTNC, active-high
    output reg  [3:0] o_vga_r,
    output reg  [3:0] o_vga_g,
    output reg  [3:0] o_vga_b,
    output reg        o_hsync,    // active-high
    output reg        o_vsync     // active-high
);

    wire        pix_clk;
    wire        pix_rst;
    wire [10:0] h_cnt;
    wire [9:0]  v_cnt;
    wire        hsync, vsync, de, vblank_unused;

    /* verilator lint_off PINCONNECTEMPTY */
    vga_clk_rst u_vga_clk_rst (
        .i_clk     (i_xtal),
        .i_rst     (i_rst),
        .o_pix_clk (pix_clk),
        .o_rst     (),            // no i_xtal-domain logic in this test
        .o_pix_rst (pix_rst)
    );
    /* verilator lint_on PINCONNECTEMPTY */

    vga_timing u_vga_timing (
        .i_clk    (pix_clk),
        .i_rst    (pix_rst),
        .o_h_cnt  (h_cnt),
        .o_v_cnt  (v_cnt),
        .o_hsync  (hsync),
        .o_vsync  (vsync),
        .o_de     (de),
        .o_vblank (vblank_unused)
    );

    wire border = (h_cnt == 11'd0) || (h_cnt == 11'd1279);

    // Crop ruler: the 8 lines at the top and bottom edges are coloured by
    // their distance d from the edge (d = 0 is the outermost line), so the
    // first visible colour tells how many lines the monitor cuts off.
    wire       ruler = (v_cnt < 10'd8) || (v_cnt >= 10'd712 && v_cnt < 10'd720);
    wire [2:0] d_bot = 3'd7 - v_cnt[2:0];   // (719 - v_cnt) mod 8, 719 mod 8 = 7
    wire [2:0] d     = (v_cnt < 10'd8) ? v_cnt[2:0] : d_bot;
    reg [11:0] ruler_color;
    always @(*)
        case (d)
            3'd0:    ruler_color = 12'hF00;  // red
            3'd1:    ruler_color = 12'h0F0;  // green
            3'd2:    ruler_color = 12'h00F;  // blue
            3'd3:    ruler_color = 12'hFF0;  // yellow
            3'd4:    ruler_color = 12'h0FF;  // cyan
            3'd5:    ruler_color = 12'hF0F;  // magenta
            3'd6:    ruler_color = 12'hFFF;  // white
            default: ruler_color = 12'hF80;  // orange
        endcase

    reg [11:0] bar;   // {R, G, B}
    always @(*)
        if      (h_cnt < 11'd160)  bar = 12'hFFF;  // white
        else if (h_cnt < 11'd320)  bar = 12'hFF0;  // yellow
        else if (h_cnt < 11'd480)  bar = 12'h0FF;  // cyan
        else if (h_cnt < 11'd640)  bar = 12'h0F0;  // green
        else if (h_cnt < 11'd800)  bar = 12'hF0F;  // magenta
        else if (h_cnt < 11'd960)  bar = 12'hF00;  // red
        else if (h_cnt < 11'd1120) bar = 12'h00F;  // blue
        else                      bar = 12'h000;  // black

    // Output registers. de is high during reset, so RGB is cleared by reset.
    always @(posedge pix_clk or posedge pix_rst)
        if (pix_rst) begin
            {o_vga_r, o_vga_g, o_vga_b} <= 12'h000;
            o_hsync <= 1'b0;
            o_vsync <= 1'b0;
        end else begin
            {o_vga_r, o_vga_g, o_vga_b} <= !de    ? 12'h000     :
                                           ruler  ? ruler_color :
                                           border ? 12'hFFF     : bar;
            o_hsync <= hsync;
            o_vsync <= vsync;
        end

endmodule
