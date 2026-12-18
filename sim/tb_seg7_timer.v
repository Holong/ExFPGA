`timescale 1ns / 1ps

// Self-checking testbench for seg7_timer_top.
// Shortened timing: one "second" = DIV clocks, each digit lit for 1 clock.
// Runs one full day plus a few seconds and checks, after every tick:
//   - the BCD counter against a reference count of elapsed seconds
//   - one full refresh of the display (anodes, segments, decimal points)
module tb_seg7_timer;

    localparam DIV          = 16;
    localparam REFRESH_BITS = 3;
    localparam CLK_PERIOD   = 10;
    localparam DAY          = 24 * 60 * 60;

    reg        clk = 1'b0;
    reg        rst = 1'b1;
    wire [6:0] seg;
    wire       dp;
    wire [7:0] an;

    integer errors = 0;
    integer sec;

    seg7_timer_top #(
        .CLK_FREQ     (DIV),
        .REFRESH_BITS (REFRESH_BITS)
    ) u_dut (
        .i_xtal (clk),
        .i_rst  (rst),
        .o_seg  (seg),
        .o_dp   (dp),
        .o_an   (an)
    );

    always #(CLK_PERIOD / 2) clk = ~clk;

    // Expected BCD digit at display position pos (0 = rightmost) after t seconds.
    function [3:0] exp_digit;
        input integer t;
        input integer pos;
        integer h, m, s;
        begin
            h = t / 3600;
            m = (t / 60) % 60;
            s = t % 60;
            case (pos)
                0:       exp_digit = s % 10;
                1:       exp_digit = s / 10;
                2:       exp_digit = m % 10;
                3:       exp_digit = m / 10;
                4:       exp_digit = h % 10;
                5:       exp_digit = h / 10;
                default: exp_digit = 4'd0;
            endcase
        end
    endfunction

    // Segment pattern {g, f, e, d, c, b, a}, active-low.
    function [6:0] seg_of;
        input [3:0] d;
        begin
            case (d)
                4'd0: seg_of = 7'b1000000;
                4'd1: seg_of = 7'b1111001;
                4'd2: seg_of = 7'b0100100;
                4'd3: seg_of = 7'b0110000;
                4'd4: seg_of = 7'b0011001;
                4'd5: seg_of = 7'b0010010;
                4'd6: seg_of = 7'b0000010;
                4'd7: seg_of = 7'b1111000;
                4'd8: seg_of = 7'b0000000;
                4'd9: seg_of = 7'b0010000;
                default: seg_of = 7'bx;
            endcase
        end
    endfunction

    task report_error;
        input [8*64-1:0] msg;
        begin
            if (errors < 10)
                $display("ERROR @%0d ns: %0s", $time, msg);
            errors = errors + 1;
        end
    endtask

    task check_counter;
        input integer t;
        begin
            if ({u_dut.hour_tens, u_dut.hour_ones, u_dut.min_tens,
                 u_dut.min_ones,  u_dut.sec_tens,  u_dut.sec_ones} !==
                {exp_digit(t, 5), exp_digit(t, 4), exp_digit(t, 3),
                 exp_digit(t, 2), exp_digit(t, 1), exp_digit(t, 0)}) begin
                $display("  counter %0d%0d.%0d%0d.%0d%0d, expected t=%0d s",
                         u_dut.hour_tens, u_dut.hour_ones, u_dut.min_tens,
                         u_dut.min_ones, u_dut.sec_tens, u_dut.sec_ones, t);
                report_error("counter mismatch");
            end
        end
    endtask

    // Sample 8 consecutive cycles (one full refresh) and check every lit digit.
    task check_display;
        input integer t;
        integer k, idx;
        reg [5:0] seen;
        begin
            seen = 6'b0;
            for (k = 0; k < 8; k = k + 1) begin
                @(negedge clk);
                case (an)
                    8'b1111_1110: idx = 0;
                    8'b1111_1101: idx = 1;
                    8'b1111_1011: idx = 2;
                    8'b1111_0111: idx = 3;
                    8'b1110_1111: idx = 4;
                    8'b1101_1111: idx = 5;
                    8'b1111_1111: idx = -1;   // digits 6, 7 are off
                    default: begin
                        idx = -1;
                        report_error("invalid anode pattern");
                    end
                endcase
                if (idx >= 0) begin
                    seen[idx] = 1'b1;
                    if (seg !== seg_of(exp_digit(t, idx)))
                        report_error("segment mismatch");
                    if (dp !== ((idx == 2 || idx == 4) ? 1'b0 : 1'b1))
                        report_error("decimal point mismatch");
                end
            end
            if (seen !== 6'b111111)
                report_error("not all six digits were lit");
        end
    endtask

    initial begin
        // Reset, then check 00.00.00 before the first tick.
        repeat (4) @(negedge clk);
        rst = 1'b0;
        repeat (3) @(negedge clk);
        check_counter(0);
        check_display(0);

        // One full day plus a few seconds: covers every carry and 23.59.59 -> 00.00.00.
        for (sec = 1; sec <= DAY + 5; sec = sec + 1) begin
            @(posedge u_dut.tick);
            @(negedge clk);             // counter samples tick on the next edge
            @(negedge clk);
            check_counter(sec % DAY);
            @(negedge clk);             // display output is registered
            check_display(sec % DAY);
        end

        // Reset while running.
        rst = 1'b1;
        repeat (4) @(negedge clk);
        check_counter(0);

        if (errors == 0)
            $display("TEST PASSED");
        else
            $display("TEST FAILED: %0d error(s)", errors);
        $finish;
    end

endmodule
