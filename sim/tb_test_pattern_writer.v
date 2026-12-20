`timescale 1ns / 1ps

// Self-checking testbench for test_pattern_writer (docs/vga_spec.md §4
// "컬러바 테스트 패턴", write timing from "데모"). vblank is modelled in the
// clk domain with the real frame timing: 16.667 ms period, 666.7 us high.
//   1. a write burst starts on every 2nd vblank rise only (2nd, 4th, ...),
//      2 clk edges after the rise; never on odd rises, never elsewhere
//   2. each burst: 57,600 consecutive cycles, addresses 0..57599 in order,
//      data = border FF, else bar colour by x/40 (reference uses division)
//   3. each burst ends while vblank is still high
//   4. reset released in the middle of vblank: that vblank is not a rise;
//      the 2nd full rise after release starts the next burst
//   5. reset in the middle of a burst: o_we drops after one clk edge
module tb_test_pattern_writer;

    localparam FB_SIZE  = 57600;
    localparam VB_HIGH  = 66667;      // 666.67 us at 100 MHz
    localparam VB_LOW   = 1600000;    // rest of the 16.667 ms frame

    reg         clk    = 1'b0;
    reg         rst    = 1'b1;
    reg         vblank = 1'b0;
    wire        we;
    wire [15:0] addr;
    wire [7:0]  data;

    integer errors = 0;
    integer cyc    = 0;      // clk edges so far
    integer rises  = 0;      // vblank rises since the last reset release
    integer rise_cyc;        // edge at which vblank rose
    integer bursts = 0;      // complete bursts
    integer idx    = 0;      // position inside the current burst
    integer start_cyc;
    reg     in_burst = 1'b0;
    reg     allow_cut = 1'b0; // set when reset may end a burst early

    test_pattern_writer u_dut (
        .i_clk    (clk),
        .i_rst    (rst),
        .i_vblank (vblank),
        .o_we     (we),
        .o_addr   (addr),
        .o_data   (data)
    );

    always #5 clk = ~clk;

    function [7:0] ref_pix;
        input integer a;
        integer x, y;
        begin
            x = a % 320;
            y = a / 320;
            if (x == 0 || x == 319 || y == 0 || y == 179)
                ref_pix = 8'hFF;
            else
                case (x / 40)
                    0: ref_pix = 8'hFF;
                    1: ref_pix = 8'hFC;
                    2: ref_pix = 8'h1F;
                    3: ref_pix = 8'h1C;
                    4: ref_pix = 8'hE3;
                    5: ref_pix = 8'hE0;
                    6: ref_pix = 8'h03;
                    default: ref_pix = 8'h00;
                endcase
        end
    endfunction

    task err;
        input [8*48-1:0] msg;
        begin
            if (errors < 10)
                $display("%12.1f ns  ERROR %0s (idx %0d addr %0d data %h)",
                         $realtime, msg, idx, addr, data);
            errors = errors + 1;
        end
    endtask

    // vblank changes right after a clk edge, like a flop in the clk domain
    task vb_period;
        begin
            @(posedge clk) #1 vblank = 1'b1;
            repeat (VB_HIGH) @(posedge clk);
            #1 vblank = 1'b0;
            repeat (VB_LOW) @(posedge clk);
        end
    endtask

    // count edges and rises (the rise is visible from edge cyc onwards)
    always @(posedge clk) begin
        cyc = cyc + 1;
    end
    reg vb_seen = 1'b1;
    always @(negedge clk) begin
        if (rst) begin
            rises   = 0;
            vb_seen = 1'b1;   // as the DUT: vblank high at release is no rise
        end else begin
            if (vblank && !vb_seen) begin
                rises    = rises + 1;
                rise_cyc = cyc;
            end
            vb_seen = vblank;
        end
    end

    // burst checker, sampled between edges
    always @(negedge clk) #0.1 begin
        if (we) begin
            if (!in_burst) begin
                in_burst  = 1'b1;
                idx       = 0;
                start_cyc = cyc;
                if (rises == 0 || rises % 2 != 0)
                    err("write burst started after an odd vblank rise");
                else if (start_cyc != rise_cyc + 2)
                    err("write burst not 2 clk edges after the vblank rise");
            end
            if (!vblank)                 err("write outside vblank");
            if (idx >= FB_SIZE)          err("burst longer than 57600");
            else begin
                if (addr !== idx)         err("address out of order");
                if (data !== ref_pix(idx)) err("pixel value");
            end
            idx = idx + 1;
        end else if (in_burst) begin
            in_burst = 1'b0;
            if (idx == FB_SIZE) begin
                bursts = bursts + 1;
                $display("%12.1f ns  burst %0d done: 57600 writes, vblank rise %0d",
                         $realtime, bursts, rises);
            end else if (allow_cut)
                $display("%12.1f ns  burst cut by reset after %0d writes", $realtime, idx);
            else
                err("burst ended early");
        end
    end

    // Watchdog: a normal run ends near 134 ms. A wait that never comes true
    // (e.g. a burst on the wrong vblank) must fail, not hang.
    initial begin
        #150_000_000;
        $display("ERROR timeout: test did not finish (a wait never came true)");
        $display("TEST FAILED: timeout");
        $finish;
    end

    initial begin
        $display("--- 1-3. four vblanks from reset: bursts on rises 2 and 4");
        repeat (5) @(posedge clk);
        #1 rst = 1'b0;
        repeat (4) vb_period;
        if (bursts != 2) begin
            $display("  ERROR expected 2 bursts, saw %0d", bursts);
            errors = errors + 1;
        end

        $display("--- 4. reset released in the middle of vblank");
        @(posedge clk) #1 vblank = 1'b1;
        repeat (1000) @(posedge clk);
        #1 rst = 1'b1;
        repeat (5) @(posedge clk);
        #1 rst = 1'b0;                 // vblank still high
        repeat (VB_HIGH - 1005) @(posedge clk);
        #1 vblank = 1'b0;
        repeat (VB_LOW) @(posedge clk);
        if (bursts != 2) begin
            $display("  ERROR write started on the vblank reset was released in");
            errors = errors + 1;
        end
        vb_period;                     // rise 1 after release: no write
        if (bursts != 2) begin
            $display("  ERROR write on the 1st rise after reset");
            errors = errors + 1;
        end
        vb_period;                     // rise 2: write
        if (bursts != 3) begin
            $display("  ERROR expected a write on the 2nd rise after reset");
            errors = errors + 1;
        end

        $display("--- 5. reset in the middle of a burst");
        vb_period;                     // rise 3: none
        @(posedge clk) #1 vblank = 1'b1;   // rise 4: burst starts
        wait (we && idx == 1000);
        allow_cut = 1'b1;
        @(posedge clk) #1 rst = 1'b1;
        @(posedge clk) #1;
        if (we !== 1'b0) err("o_we still high one edge after reset");
        repeat (3) @(posedge clk);
        #1 rst = 1'b0;
        repeat (VB_HIGH) @(posedge clk);
        #1 vblank = 1'b0;
        repeat (1000) @(posedge clk);
        if (we !== 1'b0 || bursts != 3) begin
            $display("  ERROR writing resumed after reset without a new rise");
            errors = errors + 1;
        end

        if (errors == 0) $display("TEST PASSED");
        else             $display("TEST FAILED: %0d errors", errors);
        $finish;
    end

endmodule
