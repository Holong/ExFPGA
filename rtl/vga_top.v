`timescale 1ns / 1ps

// VGA controller top (docs/vga_spec.md): 320x180 8bpp frame buffer shown
// 4x scaled at 1280x720@60Hz on the Nexys4-DDR VGA port.
// SW[0] picks what is written to the frame buffer: 0 = colour-bar test
// pattern, 1 = demo. Both writers run in step (same clock, reset and
// vblank) and start every frame write on the same cycle; the selection is
// taken from SW[0] while they are idle and held for the whole write, so
// one frame never mixes the two screens. The palette write port is unused
// for now (we = 0).
module vga_top (
    input  wire       i_xtal,     // 100 MHz
    input  wire       i_rst,      // BTNC, active-high
    input  wire       i_sw0,      // SW[0]: 0 = test pattern, 1 = demo
    output wire [3:0] o_vga_r,
    output wire [3:0] o_vga_g,
    output wire [3:0] o_vga_b,
    output wire       o_hsync,    // active-high
    output wire       o_vsync     // active-high
);

    wire clk = i_xtal;
    wire rst;
    wire pix_clk;
    wire pix_rst;
    wire vblank;

    vga_clk_rst u_vga_clk_rst (
        .i_clk     (clk),
        .i_rst     (i_rst),
        .o_pix_clk (pix_clk),
        .o_rst     (rst),
        .o_pix_rst (pix_rst)
    );

    // ---------------- frame buffer writers (clk) ----------------
    wire        tp_we,   demo_we;
    wire [15:0] tp_addr, demo_addr;
    wire [7:0]  tp_data, demo_data;

    test_pattern_writer u_test_pattern_writer (
        .i_clk    (clk),
        .i_rst    (rst),
        .i_vblank (vblank),
        .o_we     (tp_we),
        .o_addr   (tp_addr),
        .o_data   (tp_data)
    );

    demo_writer u_demo_writer (
        .i_clk    (clk),
        .i_rst    (rst),
        .i_vblank (vblank),
        .o_we     (demo_we),
        .o_addr   (demo_addr),
        .o_data   (demo_data)
    );

    // SW[0] is asynchronous to clk: synchronize, then sample only while no
    // frame write is in progress, so it is fixed from the first write of a
    // frame to the last.
    wire sw0_sync;
    sync_2ff u_sync_sw0 (
        .i_clk (clk),
        .i_d   (i_sw0),
        .o_q   (sw0_sync)
    );

    reg sel_demo;
    always @(posedge clk)
        if (rst)
            sel_demo <= 1'b0;
        else if (!tp_we && !demo_we)
            sel_demo <= sw0_sync;

    wire        fb_we    = sel_demo ? demo_we   : tp_we;
    wire [15:0] fb_waddr = sel_demo ? demo_addr : tp_addr;
    wire [7:0]  fb_wdata = sel_demo ? demo_data : tp_data;

    // ---------------- core ----------------
    vga_core u_vga_core (
        .i_clk       (clk),
        .i_fb_we     (fb_we),
        .i_fb_waddr  (fb_waddr),
        .i_fb_wdata  (fb_wdata),
        .i_pal_we    (1'b0),
        .i_pal_waddr (8'd0),
        .i_pal_wdata (12'd0),
        .o_vblank    (vblank),
        .i_pix_clk   (pix_clk),
        .i_pix_rst   (pix_rst),
        .o_r         (o_vga_r),
        .o_g         (o_vga_g),
        .o_b         (o_vga_b),
        .o_hsync     (o_hsync),
        .o_vsync     (o_vsync)
    );

endmodule
