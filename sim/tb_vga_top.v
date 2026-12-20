`timescale 1ns / 1ps

// Pin-level testbench for vga_top (docs/vga_spec.md). Only the top's pins
// are judged; the DUT's pix_clk and writer enables are read from inside
// just to sample at the right time and to flip SW[0] mid-write.
// Timeline (frames counted from the first full frame decoded at the pins,
// which is the 2nd frame after reset release; writes happen on the 2nd,
// 4th, 6th vblank rise and show from the next frame):
//   frame 1       : frame buffer still all 0 (black inside, no border)
//   frames 2..5   : SW[0]=0 -> colour-bar test pattern
//                   SW[0] goes to 1 in the middle of the write shown from
//                   frame 4: that write must stay a test pattern (no mix)
//   frame 6       : demo, (x + y + 2) inside an FF border (3rd write)
// Checked on every pix_clk cycle of every decoded frame:
//   1. HSync high exactly for h 1390..1429, VSync high for v 725..729
//      (positions found from the first VSync rise, then free-running)
//   2. RGB 0 outside the 1280x720 active area
//   3. inside it, every pixel decodes (RGB332 palette) to an index, and the
//      whole frame matches one screen: zero, test pattern or demo; the demo
//      frame number comes from pixel (1, 1)
// Then: BTNC pressed -> RGB, HSync, VSync all 0.
module tb_vga_top;

    localparam H_TOTAL = 1650;
    localparam V_TOTAL = 750;

    reg        xtal = 1'b0;
    reg        rst  = 1'b1;
    reg        sw0  = 1'b0;
    wire [3:0] r, g, b;
    wire       hs, vs;

    integer errors = 0;

    vga_top u_dut (
        .i_xtal  (xtal),
        .i_rst   (rst),
        .i_sw0   (sw0),
        .o_vga_r (r),
        .o_vga_g (g),
        .o_vga_b (b),
        .o_hsync (hs),
        .o_vsync (vs)
    );

    always #5 xtal = ~xtal;

    wire pix_clk = u_dut.pix_clk;

    // ---------------- reference screens (frame buffer index) ----------------
    function [7:0] tp_idx;
        input integer x, y;
        begin
            if (x == 0 || x == 319 || y == 0 || y == 179) tp_idx = 8'hFF;
            else case (x / 40)
                0: tp_idx = 8'hFF;  1: tp_idx = 8'hFC;
                2: tp_idx = 8'h1F;  3: tp_idx = 8'h1C;
                4: tp_idx = 8'hE3;  5: tp_idx = 8'hE0;
                6: tp_idx = 8'h03;  default: tp_idx = 8'h00;
            endcase
        end
    endfunction

    function [7:0] demo_idx;
        input integer x, y, f;
        begin
            if (x == 0 || x == 319 || y == 0 || y == 179) demo_idx = 8'hFF;
            else demo_idx = (x + y + f) % 256;
        end
    endfunction

    function [11:0] rgb332;
        input [7:0] c;
        rgb332 = {c[7:5], c[7], c[4:2], c[4], c[1:0], c[1:0]};
    endfunction

    // ---------------- pin decoder ----------------
    integer h = -1, v = -1;      // -1 until the first VSync rise
    reg     vs_prev = 1'b0;
    integer frame = 0;           // decoded frames
    // per-frame verdicts
    reg     ok_zero, ok_tp, ok_demo;
    integer demo_f;
    reg [7:0] idx;
    // expected screen per frame: 0 = zero, 1 = test pattern, 2 = demo
    integer exp_kind [0:7];
    integer exp_f    [0:7];
    integer seen_kind;

    task err;
        input [8*40-1:0] msg;
        begin
            if (errors < 10)
                $display("%12.1f ns  ERROR frame %0d h=%0d v=%0d: %0s (rgb %h hs %b vs %b)",
                         $realtime, frame, h, v, msg, {r, g, b}, hs, vs);
            errors = errors + 1;
        end
    endtask

    task end_frame;
        begin
            if (ok_tp)        seen_kind = 1;
            else if (ok_demo) seen_kind = 2;
            else if (ok_zero) seen_kind = 0;
            else              seen_kind = -1;
            $display("%12.1f ns  frame %0d: %0s", $realtime, frame,
                     seen_kind == 1 ? "test pattern" :
                     seen_kind == 2 ? "demo" :
                     seen_kind == 0 ? "all zero" : "MIXED / unknown");
            if (seen_kind == 2) $display("               demo frame number %0d", demo_f);
            if (frame >= 1 && frame <= 6) begin
                if (seen_kind != exp_kind[frame] ||
                    (seen_kind == 2 && demo_f != exp_f[frame])) begin
                    $display("  ERROR frame %0d expected %0d (f %0d)", frame,
                             exp_kind[frame], exp_f[frame]);
                    errors = errors + 1;
                end
            end
        end
    endtask

    always @(negedge pix_clk) if (!rst) begin
        // position: lock on the first VSync rise (v=725, h=0), then count
        if (vs && !vs_prev && v < 0) begin
            h = 0; v = 725;
        end else if (v >= 0) begin
            h = h + 1;
            if (h == H_TOTAL) begin
                h = 0;
                v = (v + 1) % V_TOTAL;
            end
        end
        vs_prev = vs;

        if (v >= 0) begin
            if (h == 0 && v == 0) begin
                frame   = frame + 1;
                ok_zero = 1'b1; ok_tp = 1'b1; ok_demo = 1'b1;
                demo_f  = -1;
            end

            if (hs !== (h >= 1390 && h < 1430)) err("HSync");
            if (vs !== (v >= 725 && v < 730))   err("VSync");

            if (frame > 0) begin
                if (h < 1280 && v < 720) begin
                    idx = {r[3:1], g[3:1], b[3:2]};
                    if ({r, g, b} !== rgb332(idx)) begin
                        err("RGB is not an initial palette colour");
                        ok_zero = 1'b0; ok_tp = 1'b0; ok_demo = 1'b0;
                    end else begin
                        if (h == 4 && v == 4)            // fb pixel (1, 1)
                            demo_f = (idx - 2 + 256) % 256;
                        if (idx != 0)                              ok_zero = 1'b0;
                        if (idx != tp_idx(h / 4, v / 4))           ok_tp   = 1'b0;
                        if (demo_f < 0 ? (idx != 8'hFF)            // row 0: border
                                       : (idx != demo_idx(h / 4, v / 4, demo_f)))
                                                                   ok_demo = 1'b0;
                    end
                end else if ({r, g, b} !== 12'd0)
                    err("RGB not 0 outside the active area");

                if (h == H_TOTAL - 1 && v == V_TOTAL - 1)
                    end_frame;
            end
        end
    end

    // stop after a fixed time if a wait never comes true
    initial begin
        #140_000_000;
        $display("ERROR timeout: test did not finish");
        $display("TEST FAILED: timeout");
        $finish;
    end

    initial begin
        exp_kind[1] = 0;
        exp_kind[2] = 1; exp_kind[3] = 1; exp_kind[4] = 1; exp_kind[5] = 1;
        exp_kind[6] = 2; exp_f[6] = 2;

        $display("--- reset, SW[0]=0");
        #100 rst = 1'b0;

        // 2nd frame write (shown from frame 4): flip SW[0] in the middle of it
        wait (u_dut.tp_we); wait (!u_dut.tp_we);   // 1st write done
        wait (u_dut.tp_we);
        repeat (20000) @(posedge xtal);
        $display("%12.1f ns  SW[0] -> 1 in the middle of a frame write", $realtime);
        sw0 = 1'b1;
        if (!u_dut.tp_we) begin
            $display("  ERROR the write ended before SW[0] changed");
            errors = errors + 1;
        end

        wait (frame == 7);
        if (seen_kind < 0) begin
            $display("  ERROR last frame not identified");
            errors = errors + 1;
        end

        $display("--- BTNC pressed");
        @(negedge pix_clk);
        rst = 1'b1;
        #20;
        if ({r, g, b, hs, vs} !== 14'd0) begin
            $display("  ERROR outputs not 0 in reset: rgb %h hs %b vs %b", {r, g, b}, hs, vs);
            errors = errors + 1;
        end
        #2000;
        if ({r, g, b, hs, vs} !== 14'd0) begin
            $display("  ERROR outputs not 0 while reset is held");
            errors = errors + 1;
        end

        if (errors == 0) $display("TEST PASSED");
        else             $display("TEST FAILED: %0d errors", errors);
        $finish;
    end

endmodule
