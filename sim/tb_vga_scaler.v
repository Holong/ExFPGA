`timescale 1ns / 1ps

// Self-checking testbench for vga_scaler driven by vga_timing
// (docs/vga_spec.md §4 "4배 확대"). Over two full frames:
//   1. every active pixel: o_addr == (v/4)*320 + h/4 (reference uses * and /)
//   2. every pixel, active or not: o_addr stays inside 0..57599
//   3. per frame, every frame buffer address 0..57599 is read for exactly
//      16 active pixels (one 4x4 block each)
// then a reset in the middle of a frame, and one more frame checked as in 1-3.
module tb_vga_scaler;

    localparam real PIX_HALF = 1000.0 / 74.25 / 2.0;  // 74.25 MHz
    localparam FB_SIZE   = 57600;
    localparam FRAME_CYC = 1650 * 750;

    reg         clk = 1'b0;
    reg         rst = 1'b0;
    wire [10:0] h_cnt;
    wire [9:0]  v_cnt;
    wire        hsync, vsync, de, vblank;
    wire [15:0] addr;

    integer errors = 0;
    integer frames = 0;
    integer hits [0:FB_SIZE-1];
    integer n, a;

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

    vga_scaler u_dut (
        .i_clk   (clk),
        .i_rst   (rst),
        .i_h_cnt (h_cnt),
        .i_v_cnt (v_cnt),
        .o_addr  (addr)
    );

    always #(PIX_HALF) clk = ~clk;

    task clear_hits;
        begin
            for (a = 0; a < FB_SIZE; a = a + 1) hits[a] = 0;
        end
    endtask

    // Check every address was read 16 times in the frame just finished.
    task check_hits;
        integer bad;
        begin
            bad = 0;
            for (a = 0; a < FB_SIZE; a = a + 1)
                if (hits[a] !== 16) begin
                    if (bad < 5)
                        $display("  ERROR address %0d read %0d times (expected 16)", a, hits[a]);
                    bad = bad + 1;
                end
            frames = frames + 1;
            $display("%12.1f ns  FRAME %0d  addresses read 16 times: %0d of %0d",
                     $realtime, frames, FB_SIZE - bad, FB_SIZE);
            errors = errors + bad;
        end
    endtask

    // Sample the current pixel (just before the next clock edge).
    task check_pixel;
        begin
            if (^addr === 1'bx || addr >= FB_SIZE) begin   // any x bit, or out of range
                if (errors < 10)
                    $display("%12.1f ns  ERROR h=%0d v=%0d address %0d out of range",
                             $realtime, h_cnt, v_cnt, addr);
                errors = errors + 1;
            end else if (de) begin
                if (addr !== (v_cnt / 4) * 320 + h_cnt / 4) begin
                    if (errors < 10)
                        $display("%12.1f ns  ERROR h=%0d v=%0d address %0d, expected %0d",
                                 $realtime, h_cnt, v_cnt, addr, (v_cnt / 4) * 320 + h_cnt / 4);
                    errors = errors + 1;
                end
                hits[addr] = hits[addr] + 1;
            end
        end
    endtask

    // Check n_frames frames, starting at (0, 0).
    task run_frames;
        input integer n_frames;
        integer f;
        begin
            for (f = 0; f < n_frames; f = f + 1) begin
                clear_hits;
                for (n = 0; n < FRAME_CYC; n = n + 1) begin
                    @(negedge clk);
                    check_pixel;
                end
                check_hits;
            end
        end
    endtask

    initial begin
        $display("--- 1-3. two frames from reset");
        #5 rst = 1'b1;
        repeat (3) @(posedge clk);
        @(posedge clk) #1 rst = 1'b0;   // first cycle after release is (0, 0)
        run_frames(2);

        $display("--- reset mid-frame, then one more frame");
        wait (v_cnt == 400 && h_cnt == 700);
        @(negedge clk) rst = 1'b1;
        repeat (5) @(posedge clk);
        @(posedge clk) #1 rst = 1'b0;
        run_frames(1);

        if (frames != 3) begin
            $display("ERROR expected 3 checked frames, saw %0d", frames);
            errors = errors + 1;
        end
        if (errors == 0)
            $display("TEST PASSED");
        else
            $display("TEST FAILED: %0d errors", errors);
        $finish;
    end

endmodule
