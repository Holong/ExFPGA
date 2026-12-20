`timescale 1ns / 1ps

// Self-checking testbench for vga_clk_rst (docs/vga_spec.md §3), using the
// unisim MMCME2_BASE model:
//   1. while i_rst is high, both domain resets are high
//   2. after i_rst falls, both resets stay high until the MMCM locks, then
//      fall exactly 2 edges of their own clock after LOCKED rises
//   3. o_pix_clk averages 74.25 MHz (13.468 ns) over 1000 cycles
//   4. i_rst asserted between clock edges raises both resets at once, and
//      the release sequence of test 2 repeats after the MMCM locks again
module tb_vga_clk_rst;

    localparam real PIX_PERIOD = 1000.0 / 74.25;   // 13.4680 ns

    reg  clk = 1'b0;
    reg  rst = 1'b0;
    wire pix_clk;
    wire o_rst;
    wire o_pix_rst;
    wire locked = u_dut.locked;

    integer errors   = 0;
    integer releases = 0;     // completed o_rst releases
    integer rel_target;       // releases count wait_release waits for
    integer clk_since_lock;
    integer pix_since_lock;
    realtime t_clk, t_pix, t0;
    integer n;

    vga_clk_rst u_dut (
        .i_clk     (clk),
        .i_rst     (rst),
        .o_pix_clk (pix_clk),
        .o_rst     (o_rst),
        .o_pix_rst (o_pix_rst)
    );

    always #5 clk = ~clk;

    // Edge times and edge counts since LOCKED rose.
    always @(posedge clk)     begin t_clk = $realtime; clk_since_lock = clk_since_lock + 1; end
    always @(posedge pix_clk) begin t_pix = $realtime; pix_since_lock = pix_since_lock + 1; end
    always @(posedge locked) begin
        clk_since_lock = 0;
        pix_since_lock = 0;
        $display("%10.1f ns  LOCKED rose", $realtime);
    end

    // Each reset release: MMCM locked, i_rst low, on its own clock edge,
    // and exactly 2 edges after LOCKED rose.
    always @(negedge o_rst) begin
        $display("%10.1f ns  o_rst released, %0d clk edges after lock", $realtime, clk_since_lock);
        if (!locked || rst)            begin $display("  ERROR o_rst released while unlocked or in reset"); errors = errors + 1; end
        if ($realtime != t_clk)        begin $display("  ERROR o_rst release not on a clk edge"); errors = errors + 1; end
        if (clk_since_lock != 2)       begin $display("  ERROR expected 2 clk edges after lock"); errors = errors + 1; end
        releases = releases + 1;
    end

    always @(negedge o_pix_rst) begin
        $display("%10.1f ns  o_pix_rst released, %0d pix_clk edges after lock", $realtime, pix_since_lock);
        if (!locked || rst)            begin $display("  ERROR o_pix_rst released while unlocked or in reset"); errors = errors + 1; end
        if ($realtime != t_pix)        begin $display("  ERROR o_pix_rst release not on a pix_clk edge"); errors = errors + 1; end
        if (pix_since_lock != 2)       begin $display("  ERROR expected 2 pix_clk edges after lock"); errors = errors + 1; end
    end

    task expect_both_reset;
        input [8*32-1:0] where;
        begin
            if (o_rst !== 1'b1 || o_pix_rst !== 1'b1) begin
                $display("%10.1f ns  ERROR %0s: o_rst=%b o_pix_rst=%b (expected 1, 1)",
                         $realtime, where, o_rst, o_pix_rst);
                errors = errors + 1;
            end
        end
    endtask

    task wait_release;
        input integer n_release;
        begin
            rel_target = n_release;
            fork : wait_or_timeout
                begin
                    wait (releases == rel_target && o_pix_rst === 1'b0);
                    disable wait_or_timeout;
                end
                begin
                    #1000000;   // 1 ms
                    $display("%10.1f ns  ERROR timeout waiting for reset release", $realtime);
                    errors = errors + 1;
                    disable wait_or_timeout;
                end
            join
        end
    endtask

    initial begin
        // 1. reset held
        $display("--- 1. i_rst held high");
        #1 rst = 1'b1;
        #2 expect_both_reset("i_rst high, before any clock edge");
        #500 expect_both_reset("i_rst high");

        // 2. release after lock
        $display("--- 2. release i_rst, resets follow LOCKED");
        rst = 1'b0;
        #1 expect_both_reset("just after i_rst falls");
        if (locked) begin $display("  ERROR LOCKED high right after MMCM reset"); errors = errors + 1; end
        wait_release(1);

        // 3. pixel clock frequency
        $display("--- 3. pixel clock period");
        @(posedge pix_clk) t0 = $realtime;
        for (n = 0; n < 1000; n = n + 1) @(posedge pix_clk);
        $display("%10.1f ns  pix_clk average period %0.4f ns (expected %0.4f), %0.4f MHz",
                 $realtime, ($realtime - t0) / 1000.0, PIX_PERIOD, 1000.0 * 1000.0 / ($realtime - t0));
        if (($realtime - t0) / 1000.0 - PIX_PERIOD >  0.001 ||
            ($realtime - t0) / 1000.0 - PIX_PERIOD < -0.001) begin
            $display("  ERROR pix_clk period off");
            errors = errors + 1;
        end

        // 4. asynchronous assert, then release again
        $display("--- 4. i_rst pulse between clock edges");
        @(posedge clk) #3 rst = 1'b1;
        #1 expect_both_reset("1 ns after i_rst rises");
        #1000 expect_both_reset("i_rst high");
        rst = 1'b0;
        wait_release(2);

        repeat (10) @(posedge clk);
        if (errors == 0)
            $display("TEST PASSED");
        else
            $display("TEST FAILED: %0d errors", errors);
        $finish;
    end

endmodule
