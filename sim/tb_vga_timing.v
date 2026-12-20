`timescale 1ns / 1ps

// Self-checking testbench for vga_timing (docs/vga_spec.md §2, §3).
// A reference counter runs beside the DUT; every pixel clock the DUT's
// counters and flags are compared with values written from the spec's
// numbers (not from the DUT's parameters):
//   1. asynchronous reset: outputs go to (0,0) values with no clock edge
//   2. two full frames from reset: every cycle checked, per-frame totals
//      of de / hsync / vsync / vblank cycles reported and compared
//   3. reset in the middle of a frame, then restart from (0,0)
module tb_vga_timing;

    localparam real PIX_HALF = 1000.0 / 74.25 / 2.0;  // 74.25 MHz

    localparam FRAME_CYC = 1650 * 750;   // 1,237,500
    localparam EXP_DE    = 1280 * 720;   // 921,600
    localparam EXP_HS    = 40 * 750;     // hsync high cycles per frame
    localparam EXP_VS    = 5 * 1650;     // vsync high cycles per frame
    localparam EXP_VB    = 30 * 1650;    // vblank cycles per frame

    reg         clk = 1'b0;
    reg         rst = 1'b0;
    wire [10:0] h_cnt;
    wire [9:0]  v_cnt;
    wire        hsync, vsync, de, vblank;

    integer errors = 0;
    integer frames = 0;
    integer exp_h, exp_v;
    integer n_cyc, n_de, n_hs, n_vs, n_vb;

    vga_timing u_dut (
        .i_clk    (clk),
        .i_rst    (rst),
        .o_h_cnt  (h_cnt),
        .o_v_cnt  (v_cnt),
        .o_hsync  (hsync),
        .o_vsync  (vsync),
        .o_de     (de),
        .o_vblank (vblank)
    );

    always #(PIX_HALF) clk = ~clk;

    task fail;
        input [8*64-1:0] msg;
        begin
            if (errors < 10)
                $display("%12.1f ns  ERROR %0s  exp (h=%0d v=%0d)  got h=%0d v=%0d hs=%b vs=%b de=%b vb=%b",
                         $realtime, msg, exp_h, exp_v, h_cnt, v_cnt,
                         hsync, vsync, de, vblank);
            errors = errors + 1;
        end
    endtask

    // Compare the DUT with the spec for the reference position (exp_h, exp_v).
    task check_pos;
        begin
            if (h_cnt !== exp_h || v_cnt !== exp_v) fail("counter");
            if (hsync  !== (exp_h >= 1390 && exp_h <= 1429)) fail("hsync");
            if (vsync  !== (exp_v >= 725 && exp_v <= 729))   fail("vsync");
            if (de     !== (exp_h < 1280 && exp_v < 720))    fail("de");
            if (vblank !== (exp_v >= 720))                   fail("vblank");
        end
    endtask

    task count_clear;
        begin
            n_cyc = 0; n_de = 0; n_hs = 0; n_vs = 0; n_vb = 0;
        end
    endtask

    task count_pos;
        begin
            n_cyc = n_cyc + 1;
            n_de  = n_de + de;
            n_hs  = n_hs + hsync;
            n_vs  = n_vs + vsync;
            n_vb  = n_vb + vblank;
        end
    endtask

    task frame_report;
        begin
            frames = frames + 1;
            $display("%12.1f ns  FRAME %0d  cycles=%0d de=%0d hsync_high=%0d vsync_high=%0d vblank=%0d",
                     $realtime, frames, n_cyc, n_de, n_hs, n_vs, n_vb);
            if (n_cyc != FRAME_CYC || n_de != EXP_DE || n_hs != EXP_HS ||
                n_vs != EXP_VS || n_vb != EXP_VB) begin
                $display("             ERROR frame totals, expected cycles=%0d de=%0d hsync_high=%0d vsync_high=%0d vblank=%0d",
                         FRAME_CYC, EXP_DE, EXP_HS, EXP_VS, EXP_VB);
                errors = errors + 1;
            end
        end
    endtask

    // Check that reset values are present now, without waiting for a clock edge.
    task check_reset_values;
        begin
            exp_h = 0;
            exp_v = 0;
            check_pos;
        end
    endtask

    // Release reset between clock edges, then follow n_cycles pixel clocks.
    task run_from_reset;
        input integer n_cycles;
        integer n;
        begin
            @(negedge clk) rst = 1'b0;
            exp_h = 0;
            exp_v = 0;
            count_clear;
            check_pos;
            count_pos;
            for (n = 0; n < n_cycles; n = n + 1) begin
                @(posedge clk);
                #1;
                if (exp_h == 1649) begin
                    exp_h = 0;
                    exp_v = (exp_v == 749) ? 0 : exp_v + 1;
                end else begin
                    exp_h = exp_h + 1;
                end
                if (exp_h == 0 && exp_v == 0) begin
                    frame_report;
                    count_clear;
                end
                check_pos;
                count_pos;
            end
        end
    endtask

    initial begin
        // 1. asynchronous reset
        $display("--- 1. asynchronous reset at power-up");
        #5 rst = 1'b1;         // first clock edge is at ~12.3 ns
        #1 check_reset_values;
        repeat (4) @(posedge clk);
        #1 check_reset_values;

        // 2. two full frames
        $display("--- 2. two full frames, every cycle checked");
        run_from_reset(2 * FRAME_CYC + 100);
        if (frames != 2) begin
            $display("ERROR expected 2 complete frames, saw %0d", frames);
            errors = errors + 1;
        end

        // 3. reset in the middle of a frame
        wait (v_cnt == 400 && h_cnt == 700);
        $display("--- 3. reset mid-frame at h=%0d v=%0d", h_cnt, v_cnt);
        @(negedge clk) rst = 1'b1;
        #1 check_reset_values;
        repeat (10) @(posedge clk);
        #1 check_reset_values;
        run_from_reset(3 * 1650);

        if (errors == 0)
            $display("TEST PASSED");
        else
            $display("TEST FAILED: %0d errors", errors);
        $finish;
    end

endmodule
