`timescale 1ns / 1ps

// VGA core (docs/vga_spec.md §4 "모듈 구조"): frame buffer, palette, timing,
// 4x scaler and output stage. Frame buffer and palette write ports are plain
// i_clk-domain ports so the writer can be swapped without touching the core.
// o_vblank is the timing generator's vblank brought into the i_clk domain by
// a 2FF synchronizer, for the writers to find the start of vblank.
//
// Read pipeline (pix_clk), from vga_timing cycle t:
//   t   : (h, v) -> scaler address (combinational)
//   t+1 : frame buffer index
//   t+2 : palette RGB, sync/de delayed to match (vga_out)
//   t+3 : output registers -> pins
module vga_core (
    // write side, i_clk domain
    input  wire        i_clk,
    input  wire        i_fb_we,
    input  wire [15:0] i_fb_waddr,
    input  wire [7:0]  i_fb_wdata,
    input  wire        i_pal_we,
    input  wire [7:0]  i_pal_waddr,
    input  wire [11:0] i_pal_wdata,
    output wire        o_vblank,      // synchronized to i_clk
    // display side, pix_clk domain
    input  wire        i_pix_clk,
    input  wire        i_pix_rst,
    output wire [3:0]  o_r,
    output wire [3:0]  o_g,
    output wire [3:0]  o_b,
    output wire        o_hsync,       // active-high
    output wire        o_vsync        // active-high
);

    wire [10:0] h_cnt;
    wire [9:0]  v_cnt;
    wire        hsync, vsync, de, vblank;
    wire [15:0] fb_raddr;
    wire [7:0]  fb_rdata;
    wire [11:0] pal_rdata;

    vga_timing u_vga_timing (
        .i_clk    (i_pix_clk),
        .i_rst    (i_pix_rst),
        .o_h_cnt  (h_cnt),
        .o_v_cnt  (v_cnt),
        .o_hsync  (hsync),
        .o_vsync  (vsync),
        .o_de     (de),
        .o_vblank (vblank)
    );

    vga_scaler u_vga_scaler (
        .i_clk   (i_pix_clk),
        .i_rst   (i_pix_rst),
        .i_h_cnt (h_cnt),
        .i_v_cnt (v_cnt),
        .o_addr  (fb_raddr)
    );

    vga_fb u_vga_fb (
        .i_wclk  (i_clk),
        .i_we    (i_fb_we),
        .i_waddr (i_fb_waddr),
        .i_wdata (i_fb_wdata),
        .i_rclk  (i_pix_clk),
        .i_raddr (fb_raddr),
        .o_rdata (fb_rdata)
    );

    vga_palette u_vga_palette (
        .i_wclk  (i_clk),
        .i_we    (i_pal_we),
        .i_waddr (i_pal_waddr),
        .i_wdata (i_pal_wdata),
        .i_rclk  (i_pix_clk),
        .i_raddr (fb_rdata),
        .o_rdata (pal_rdata)
    );

    vga_out u_vga_out (
        .i_clk   (i_pix_clk),
        .i_rst   (i_pix_rst),
        .i_hsync (hsync),
        .i_vsync (vsync),
        .i_de    (de),
        .i_rgb   (pal_rdata),
        .o_r     (o_r),
        .o_g     (o_g),
        .o_b     (o_b),
        .o_hsync (o_hsync),
        .o_vsync (o_vsync)
    );

    // vblank is a vga_timing register, so it can feed the synchronizer directly.
    sync_2ff u_sync_vblank (
        .i_clk (i_clk),
        .i_d   (vblank),
        .o_q   (o_vblank)
    );

endmodule
