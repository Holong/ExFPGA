`timescale 1ns / 1ps

// Self-checking testbench for demo_writer (docs/vga_spec.md §4 "데모").
// vblank is modelled in the clk domain with the real frame timing:
// 16.667 ms period, 666.7 us high. test_pattern_writer runs beside it on
// the same clock, reset and vblank, as the top level will use them.
//   1. a write burst starts on every 2nd vblank rise only, 2 clk edges
//      after the rise, and ends while vblank is still high
//   2. each burst: 57,600 consecutive cycles, addresses 0..57599 in order,
//      data = FF on the outermost ring, else (x + y + frame)[7:0] where
//      frame = number of bursts completed since reset
//   3. o_we and o_addr equal test_pattern_writer's on every cycle, so the
//      top level can pick either writer per frame
//   4. reset released in the middle of vblank: frame restarts at 0, and
//      the 2nd full rise after release starts the next burst
module tb_demo_writer;

    localparam FB_SIZE  = 57600;
    localparam VB_HIGH  = 66667;      // 666.67 us at 100 MHz
    localparam VB_LOW   = 1600000;    // rest of the 16.667 ms frame

    reg         clk    = 1'b0;
    reg         rst    = 1'b1;
    reg         vblank = 1'b0;
    wire        we, tp_we;
    wire [15:0] addr, tp_addr;
    wire [7:0]  data, tp_data;

    integer errors = 0;
    integer cyc    = 0;
    integer rises  = 0;      // vblank rises since the last reset release
    integer rise_cyc;
    integer bursts = 0;      // complete bursts, all time
    integer frame  = 0;      // complete bursts since the last reset release
    integer idx    = 0;
    reg     in_burst = 1'b0;

    demo_writer u_dut (
        .i_clk    (clk),
        .i_rst    (rst),
        .i_vblank (vblank),
        .o_we     (we),
        .o_addr   (addr),
        .o_data   (data)
    );

    test_pattern_writer u_tp (
        .i_clk    (clk),
        .i_rst    (rst),
        .i_vblank (vblank),
        .o_we     (tp_we),
        .o_addr   (tp_addr),
        .o_data   (tp_data)
    );

    always #5 clk = ~clk;

    function [7:0] ref_pix;
        input integer a, f;
        integer x, y;
        begin
            x = a % 320;
            y = a / 320;
            if (x == 0 || x == 319 || y == 0 || y == 179)
                ref_pix = 8'hFF;
            else
                ref_pix = (x + y + f) % 256;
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

    task vb_period;
        begin
            @(posedge clk) #1 vblank = 1'b1;
            repeat (VB_HIGH) @(posedge clk);
            #1 vblank = 1'b0;
            repeat (VB_LOW) @(posedge clk);
        end
    endtask

    always @(posedge clk) cyc = cyc + 1;

    reg vb_seen = 1'b1;
    always @(negedge clk) begin
        if (rst) begin
            rises   = 0;
            frame   = 0;
            vb_seen = 1'b1;
        end else begin
            if (vblank && !vb_seen) begin
                rises    = rises + 1;
                rise_cyc = cyc;
            end
            vb_seen = vblank;
        end
    end

    always @(negedge clk) #0.1 begin
        if (we !== tp_we || (we && addr !== tp_addr))
            err("not in step with test_pattern_writer");
        if (we) begin
            if (!in_burst) begin
                in_burst = 1'b1;
                idx      = 0;
                if (rises == 0 || rises % 2 != 0)
                    err("write burst started after an odd vblank rise");
                else if (cyc != rise_cyc + 2)
                    err("write burst not 2 clk edges after the vblank rise");
            end
            if (!vblank)                       err("write outside vblank");
            if (idx >= FB_SIZE)                err("burst longer than 57600");
            else begin
                if (addr !== idx)               err("address out of order");
                if (data !== ref_pix(idx, frame)) err("pixel value");
            end
            idx = idx + 1;
        end else if (in_burst) begin
            in_burst = 1'b0;
            if (idx == FB_SIZE) begin
                bursts = bursts + 1;
                $display("%12.1f ns  burst %0d done: 57600 writes, frame %0d, vblank rise %0d",
                         $realtime, bursts, frame, rises);
                frame = frame + 1;
            end else
                err("burst ended early");
        end
    end

    // a normal run ends near 117 ms
    initial begin
        #130_000_000;
        $display("ERROR timeout: test did not finish (a wait never came true)");
        $display("TEST FAILED: timeout");
        $finish;
    end

    initial begin
        $display("--- 1-3. four vblanks from reset: bursts on rises 2 and 4, frame 0 and 1");
        repeat (5) @(posedge clk);
        #1 rst = 1'b0;
        repeat (4) vb_period;
        if (bursts != 2) begin
            $display("  ERROR expected 2 bursts, saw %0d", bursts);
            errors = errors + 1;
        end

        $display("--- 4. reset released in the middle of vblank: frame back to 0");
        @(posedge clk) #1 vblank = 1'b1;
        repeat (1000) @(posedge clk);
        #1 rst = 1'b1;
        repeat (5) @(posedge clk);
        #1 rst = 1'b0;
        repeat (VB_HIGH - 1005) @(posedge clk);
        #1 vblank = 1'b0;
        repeat (VB_LOW) @(posedge clk);
        vb_period;                     // rise 1 after release: no write
        vb_period;                     // rise 2: write with frame 0
        if (bursts != 3) begin
            $display("  ERROR expected one burst on the 2nd rise after reset");
            errors = errors + 1;
        end

        if (errors == 0) $display("TEST PASSED");
        else             $display("TEST FAILED: %0d errors", errors);
        $finish;
    end

endmodule
