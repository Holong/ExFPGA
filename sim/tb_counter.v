`timescale 1ns / 1ps

// Self-checking testbench for counter.
// Inputs are driven and outputs checked on the falling edge to avoid races.
module tb_counter;

    localparam WIDTH      = 4;
    localparam CLK_PERIOD = 10;     // 100 MHz

    reg              clk = 1'b0;
    reg              rst = 1'b1;
    reg              en  = 1'b0;
    wire [WIDTH-1:0] cnt;

    integer errors = 0;
    integer i;

    counter #(
        .WIDTH (WIDTH)
    ) u_counter (
        .i_clk (clk),
        .i_rst (rst),
        .i_en  (en),
        .o_cnt (cnt)
    );

    always #(CLK_PERIOD / 2) clk = ~clk;

    task check;
        input [WIDTH-1:0] expected;
        begin
            if (cnt !== expected) begin
                $display("ERROR @%0d ns: cnt=%0d, expected=%0d", $time, cnt, expected);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        // 1. Reset
        repeat (3) @(negedge clk);
        check(0);

        // 2. Count up past overflow (wraps at 2^WIDTH)
        rst = 1'b0;
        en  = 1'b1;
        for (i = 1; i <= 20; i = i + 1) begin
            @(negedge clk);
            check(i[WIDTH-1:0]);
        end

        // 3. Hold while enable is low
        en = 1'b0;
        repeat (5) begin
            @(negedge clk);
            check(20 % (1 << WIDTH));
        end

        // 4. Reset while counting
        en = 1'b1;
        repeat (3) @(negedge clk);
        rst = 1'b1;
        @(negedge clk);
        check(0);

        if (errors == 0)
            $display("TEST PASSED");
        else
            $display("TEST FAILED: %0d error(s)", errors);
        $finish;
    end

endmodule
