`timescale 1ns / 1ps

// Self-checking testbench for vga_out driven by vga_timing
// (docs/vga_spec.md §4 "출력"). The palette is modelled by a pixel colour
// f(h, v) that arrives 2 cycles after the timing signals, as frame buffer
// + palette would deliver it. f is non-zero in blanking too, so blanking
// must come from de. Every cycle is checked against a reference taken
// 3 cycles earlier (2 alignment + 1 output register):
//   1. o_hsync / o_vsync equal the vga_timing syncs of that cycle
//   2. RGB equals f(h, v) when de was 1, and 0 when de was 0
//   3. per frame: 921600 pixels with de, 30000 hsync-high, 8250 vsync-high
//   4. reset: outputs go to 0 at once (no clock edge needed), stay 0 while
//      reset is held, and the first cycles after release are blank
module tb_vga_out;

    localparam real PIX_HALF = 1000.0 / 74.25 / 2.0;  // 74.25 MHz
    localparam FRAME_CYC = 1650 * 750;
    localparam LAT       = 3;

    reg         clk = 1'b0;
    reg         rst = 1'b0;
    wire [10:0] h_cnt;
    wire [9:0]  v_cnt;
    wire        hsync, vsync, de, vblank;
    reg  [11:0] pal_d1 = 12'd0, pal_d2 = 12'd0;   // palette model
    wire [3:0]  r, g, b;
    wire        o_hs, o_vs;

    integer errors = 0;
    integer frames = 0;
    integer since_rel;            // cycles since reset release
    integer n_de, n_hs, n_vs;     // per-frame counts at the outputs
    integer n, k;

    // reference history, [0] = cycle just finished
    reg        h_hs [0:LAT-1];
    reg        h_vs [0:LAT-1];
    reg        h_de [0:LAT-1];
    reg [11:0] h_px [0:LAT-1];

    vga_timing u_vga_timing (
        .i_clk    (clk),
        .i_rst    (rst),
        .o_h_cnt  (h_cnt),
        .o_v_cnt  (v_cnt),
        .o_hsync  (hsync),
        .o_vsync  (vsync),
        .o_de     (de),
        .o_vblank (vblank)
    );

    vga_out u_dut (
        .i_clk   (clk),
        .i_rst   (rst),
        .i_hsync (hsync),
        .i_vsync (vsync),
        .i_de    (de),
        .i_rgb   (pal_d2),
        .o_r     (r),
        .o_g     (g),
        .o_b     (b),
        .o_hsync (o_hs),
        .o_vsync (o_vs)
    );

    always #(PIX_HALF) clk = ~clk;

    // Pixel colour, never all-zero so blanking cannot pass by accident.
    function [11:0] f;
        input [10:0] h;
        input [9:0]  v;
        f = {h[5:2], v[5:2], h[9:6]} | 12'h001;
    endfunction

    always @(posedge clk) begin
        pal_d1 <= f(h_cnt, v_cnt);
        pal_d2 <= pal_d1;
    end

    task err;
        input [8*40-1:0] what;
        input [11:0] got, exp;
        begin
            if (errors < 10)
                $display("%12.1f ns  ERROR %0s: got %h expected %h", $realtime, what, got, exp);
            errors = errors + 1;
        end
    endtask

    // Called once per cycle, between edges: check outputs, then push the
    // current timing values into the history.
    task step;
        reg        e_hs, e_vs;
        reg [11:0] e_rgb;
        begin
            if (since_rel < LAT) begin
                e_hs = 1'b0; e_vs = 1'b0; e_rgb = 12'd0;
            end else begin
                e_hs  = h_hs[LAT-1];
                e_vs  = h_vs[LAT-1];
                e_rgb = h_de[LAT-1] ? h_px[LAT-1] : 12'd0;
            end
            if ({r, g, b} !== e_rgb) err("rgb", {r, g, b}, e_rgb);
            if (o_hs !== e_hs)       err("hsync", o_hs, e_hs);
            if (o_vs !== e_vs)       err("vsync", o_vs, e_vs);
            if (since_rel >= LAT) begin
                n_de = n_de + h_de[LAT-1];
                n_hs = n_hs + o_hs;
                n_vs = n_vs + o_vs;
            end
            for (k = LAT-1; k > 0; k = k - 1) begin
                h_hs[k] = h_hs[k-1]; h_vs[k] = h_vs[k-1];
                h_de[k] = h_de[k-1]; h_px[k] = h_px[k-1];
            end
            h_hs[0] = hsync; h_vs[0] = vsync; h_de[0] = de; h_px[0] = f(h_cnt, v_cnt);
            since_rel = since_rel + 1;
        end
    endtask

    // Frame counts are over cycles LAT .. LAT+FRAME_CYC-1 after release,
    // i.e. exactly the output of timing cycles 0 .. FRAME_CYC-1.
    task run_frames;
        input integer n_frames;
        integer fr;
        begin
            repeat (LAT) begin @(negedge clk); step; end
            for (fr = 0; fr < n_frames; fr = fr + 1) begin
                n_de = 0; n_hs = 0; n_vs = 0;
                for (n = 0; n < FRAME_CYC; n = n + 1) begin
                    @(negedge clk);
                    step;
                end
                frames = frames + 1;
                $display("%12.1f ns  FRAME %0d  de=%0d hsync_high=%0d vsync_high=%0d",
                         $realtime, frames, n_de, n_hs, n_vs);
                if (n_de != 921600 || n_hs != 30000 || n_vs != 8250) begin
                    $display("  ERROR frame counts, expected de=921600 hsync_high=30000 vsync_high=8250");
                    errors = errors + 1;
                end
            end
        end
    endtask

    // Hold reset for a few cycles checking outputs stay 0, then release so
    // the next cycle is timing (0, 0).
    task hold_and_release;
        begin
            repeat (4) begin
                @(negedge clk);
                if ({r, g, b, o_hs, o_vs} !== 14'd0) err("in reset", {r, g, b}, 12'd0);
            end
            @(posedge clk) #1 rst = 1'b0;
            since_rel = 0;
        end
    endtask

    initial begin
        $display("--- 1-3. two frames from reset");
        #5 rst = 1'b1;
        hold_and_release;
        run_frames(2);

        $display("--- 4. async reset during active video");
        // land mid-line in a visible area, outputs showing a pixel
        wait (v_cnt == 400 && h_cnt == 700);
        @(negedge clk);
        if ({r, g, b} === 12'd0) err("before reset rgb", {r, g, b}, 12'hxxx);
        #2 rst = 1'b1;
        #1;   // well before the next clock edge
        if ({r, g, b, o_hs, o_vs} !== 14'd0) err("async reset", {r, g, b}, 12'd0);

        $display("--- 4. async reset during hsync and vsync");
        hold_and_release;
        wait (v_cnt == 727 && h_cnt == 1400);
        repeat (LAT + 1) @(negedge clk);   // both output syncs now high
        if ({o_hs, o_vs} !== 2'b11) err("before reset syncs", {o_hs, o_vs}, 2'b11);
        #2 rst = 1'b1;
        #1;
        if ({o_hs, o_vs} !== 2'b00) err("async reset syncs", {o_hs, o_vs}, 2'b00);
        hold_and_release;
        run_frames(1);

        if (frames != 3) begin
            $display("ERROR expected 3 checked frames, saw %0d", frames);
            errors = errors + 1;
        end
        if (errors == 0) $display("TEST PASSED");
        else             $display("TEST FAILED: %0d errors", errors);
        $finish;
    end

endmodule
