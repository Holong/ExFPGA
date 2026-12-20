`timescale 1ns / 1ps

// Self-checking testbench for vga_core (docs/vga_spec.md §4).
// clk 100 MHz (writes), pix_clk 74.25 MHz (display), unrelated.
// The testbench keeps its own model of frame buffer and palette contents
// and checks every output pixel against it:
//   1. while pix reset is held: RGB, HSync, VSync stay 0 (frame buffer
//      written with pattern A meanwhile)
//   2. two frames after release: every pixel's RGB is
//      palette[fb[(v/4)*320 + h/4]] when de, 0 otherwise; syncs match the
//      timing generator; 3-cycle latency from (h, v) to the pins
//      (921600 de pixels per frame)
//   3. in one vblank (found with o_vblank): rewrite the whole palette and
//      the whole frame buffer (pattern B), then check the next frame shows
//      the new contents
//   4. o_vblank is the timing vblank delayed by exactly 2 clk edges, and
//      rises once per frame
// (h, v), sync and de for the reference are taken from inside the DUT
// (u_dut.u_vga_timing) and delayed by 3 cycles here.
module tb_vga_core;

    localparam real CLK_HALF = 5.0;                    // 100 MHz
    localparam real PIX_HALF = 1000.0 / 74.25 / 2.0;  // 74.25 MHz
    localparam FB_SIZE = 57600;
    localparam LAT     = 3;

    reg         clk     = 1'b0;
    reg         pix_clk = 1'b0;
    reg         pix_rst = 1'b1;
    reg         fb_we   = 1'b0;
    reg  [15:0] fb_waddr = 16'd0;
    reg  [7:0]  fb_wdata = 8'd0;
    reg         pal_we   = 1'b0;
    reg  [7:0]  pal_waddr = 8'd0;
    reg  [11:0] pal_wdata = 12'd0;
    wire        vblank_clk;
    wire [3:0]  r, g, b;
    wire        hs, vs;

    reg  [7:0]  fb_model  [0:FB_SIZE-1];
    reg  [11:0] pal_model [0:255];

    integer errors = 0;
    integer frames = 0;
    integer n, k;

    vga_core u_dut (
        .i_clk       (clk),
        .i_fb_we     (fb_we),
        .i_fb_waddr  (fb_waddr),
        .i_fb_wdata  (fb_wdata),
        .i_pal_we    (pal_we),
        .i_pal_waddr (pal_waddr),
        .i_pal_wdata (pal_wdata),
        .o_vblank    (vblank_clk),
        .i_pix_clk   (pix_clk),
        .i_pix_rst   (pix_rst),
        .o_r         (r),
        .o_g         (g),
        .o_b         (b),
        .o_hsync     (hs),
        .o_vsync     (vs)
    );

    always #(CLK_HALF) clk     = ~clk;
    always #(PIX_HALF) pix_clk = ~pix_clk;

    // timing generator signals inside the DUT
    wire [10:0] t_h  = u_dut.u_vga_timing.o_h_cnt;
    wire [9:0]  t_v  = u_dut.u_vga_timing.o_v_cnt;
    wire        t_hs = u_dut.u_vga_timing.o_hsync;
    wire        t_vs = u_dut.u_vga_timing.o_vsync;
    wire        t_de = u_dut.u_vga_timing.o_de;
    wire        t_vb = u_dut.u_vga_timing.o_vblank;

    // RGB332 widened to RGB444: the palette's initial contents
    function [11:0] rgb332;
        input [7:0] c;
        rgb332 = {c[7:5], c[7], c[4:2], c[4], c[1:0], c[1:0]};
    endfunction

    // frame buffer patterns: every index value appears, x and y not symmetric
    function [7:0] pat_a;
        input integer x, y;
        pat_a = x * 7 + y * 13;
    endfunction

    function [7:0] pat_b;
        input integer x, y;
        pat_b = ~(x * 3 + y * 29);
    endfunction

    // new palette: differs from the initial one in every entry
    function [11:0] pal_b;
        input [7:0] i;
        pal_b = ~rgb332(i) ^ {4'h0, i};
    endfunction

    // ---------------- write tasks (clk domain) ----------------
    task write_fb;
        input sel_b;
        integer x, y;
        begin
            for (y = 0; y < 180; y = y + 1)
                for (x = 0; x < 320; x = x + 1) begin
                    @(posedge clk); #1;
                    fb_we    = 1'b1;
                    fb_waddr = y * 320 + x;
                    fb_wdata = sel_b ? pat_b(x, y) : pat_a(x, y);
                    fb_model[y * 320 + x] = fb_wdata;
                end
            @(posedge clk); #1 fb_we = 1'b0;
        end
    endtask

    task write_pal;
        integer i;
        begin
            for (i = 0; i < 256; i = i + 1) begin
                @(posedge clk); #1;
                pal_we    = 1'b1;
                pal_waddr = i;
                pal_wdata = pal_b(i);
                pal_model[i] = pal_wdata;
            end
            @(posedge clk); #1 pal_we = 1'b0;
        end
    endtask

    // ---------------- pixel checker (pix_clk domain) ----------------
    // History of the timing generator, shifted at every negedge: [0] is the
    // current cycle, [LAT] the cycle whose pixel is now at the pins.
    reg  [10:0] hh  [0:LAT];
    reg  [9:0]  hv  [0:LAT];
    reg         hhs [0:LAT];
    reg         hvs [0:LAT];
    reg         hde [0:LAT];
    integer since_rel = 0;
    reg     arm = 1'b0;      // start checking at the next frame start
    reg     chk = 1'b0;
    integer n_de;

    task err;
        input [8*24-1:0] what;
        input [11:0] got, exp;
        begin
            if (errors < 10)
                $display("%12.1f ns  ERROR %0s h=%0d v=%0d: got %h expected %h",
                         $realtime, what, hh[LAT], hv[LAT], got, exp);
            errors = errors + 1;
        end
    endtask

    always @(negedge pix_clk) begin
        if (pix_rst) begin
            since_rel = 0;
            // skip time 0: pix_clk's x->0 start is a negedge before reset acts
            if ($time > 0 && {r, g, b, hs, vs} !== 14'd0) err("in reset", {r, g, b}, 12'd0);
        end else begin
            for (k = LAT; k > 0; k = k - 1) begin
                hh[k] = hh[k-1]; hv[k] = hv[k-1];
                hhs[k] = hhs[k-1]; hvs[k] = hvs[k-1]; hde[k] = hde[k-1];
            end
            hh[0] = t_h; hv[0] = t_v; hhs[0] = t_hs; hvs[0] = t_vs; hde[0] = t_de;
            since_rel = since_rel + 1;
        end
    end

    // Compare just after the shift.
    always @(negedge pix_clk) #0.1 begin
        if (!pix_rst && since_rel > LAT) begin
            if (arm && hh[LAT] == 0 && hv[LAT] == 0) begin
                arm = 1'b0; chk = 1'b1; n_de = 0;
            end
            if (chk) begin
                check_pixel;
                if (hh[LAT] == 1649 && hv[LAT] == 749) begin
                    chk = 1'b0;
                    frames = frames + 1;
                    $display("%12.1f ns  FRAME %0d checked, de pixels %0d",
                             $realtime, frames, n_de);
                    if (n_de != 921600) begin
                        $display("  ERROR expected 921600 de pixels");
                        errors = errors + 1;
                    end
                end
            end
        end
    end

    task check_pixel;
        reg [11:0] e_rgb;
        begin
            if (hde[LAT]) begin
                e_rgb = pal_model[fb_model[(hv[LAT] / 4) * 320 + hh[LAT] / 4]];
                n_de  = n_de + 1;
            end else
                e_rgb = 12'd0;
            if ({r, g, b} !== e_rgb) err("rgb", {r, g, b}, e_rgb);
            if (hs !== hhs[LAT])   err("hsync", hs, hhs[LAT]);
            if (vs !== hvs[LAT])   err("vsync", vs, hvs[LAT]);
        end
    endtask

    // ---------------- o_vblank checker (clk domain) ----------------
    reg [1:0] vb_hist = 2'b00;   // timing vblank sampled at the last 2 clk edges
    integer   vb_rises = 0;
    reg       vb_prev  = 1'b0;
    always @(posedge clk) begin
        vb_hist <= {vb_hist[0], t_vb};
        vb_prev <= vblank_clk;
        if (vblank_clk && !vb_prev) vb_rises = vb_rises + 1;
    end
    always @(negedge clk)
        if (vblank_clk !== vb_hist[1]) begin
            if (errors < 10)
                $display("%12.1f ns  ERROR o_vblank %b, timing vblank 2 clk edges ago %b",
                         $realtime, vblank_clk, vb_hist[1]);
            errors = errors + 1;
        end

    // ---------------- sequence ----------------
    initial begin
        for (n = 0; n < 256; n = n + 1) pal_model[n] = rgb332(n);

        $display("--- 1. pix reset held, write pattern A");
        write_fb(1'b0);
        repeat (10) @(posedge pix_clk);
        @(posedge pix_clk) #1 pix_rst = 1'b0;

        $display("--- 2. two frames with pattern A, initial palette");
        arm = 1'b1;
        wait (frames == 1);
        arm = 1'b1;
        wait (frames == 2);

        $display("--- 3. rewrite palette and frame buffer in one vblank");
        @(posedge vblank_clk);
        $display("%12.1f ns  o_vblank rose, writing", $realtime);
        write_pal;
        write_fb(1'b1);
        $display("%12.1f ns  writes done, timing v=%0d (vblank %b)", $realtime, t_v, t_vb);
        if (!t_vb) begin
            $display("  ERROR writes did not finish inside vblank");
            errors = errors + 1;
        end
        arm = 1'b1;
        wait (frames == 3);

        $display("--- 4. o_vblank rises: %0d", vb_rises);
        // one rise in each of the 4 frames since release (frames 1, 2, the
        // one used for the writes in step 3, and the frame checked after it)
        if (vb_rises != 4) begin
            $display("  ERROR expected 4 o_vblank rises");
            errors = errors + 1;
        end

        if (errors == 0) $display("TEST PASSED");
        else             $display("TEST FAILED: %0d errors", errors);
        $finish;
    end

endmodule
