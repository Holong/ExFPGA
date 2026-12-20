`timescale 1ns / 1ps

// Self-checking testbench for vga_palette (docs/vga_spec.md §4 "팔레트").
// Write clock 100 MHz (clk), read clock 74.25 MHz (pix_clk), unrelated.
//   1. initial contents: all 256 entries are RGB332 widened to RGB444,
//      plus the named colour-bar colours checked against literal values
//   2. read latency is exactly 1 read-clock cycle
//   3. i_we = 0 leaves the contents unchanged
//   4. writes on the write clock are read back on the read clock (all 256)
module tb_vga_palette;

    localparam real WCLK_HALF = 5.0;                   // 100 MHz
    localparam real RCLK_HALF = 1000.0 / 74.25 / 2.0;  // 74.25 MHz

    reg         wclk  = 1'b0;
    reg         rclk  = 1'b0;
    reg         we    = 1'b0;
    reg  [7:0]  waddr = 8'd0;
    reg  [11:0] wdata = 12'd0;
    reg  [7:0]  raddr = 8'd0;
    wire [11:0] rdata;

    integer errors = 0;
    integer n;

    vga_palette u_dut (
        .i_wclk  (wclk),
        .i_we    (we),
        .i_waddr (waddr),
        .i_wdata (wdata),
        .i_rclk  (rclk),
        .i_raddr (raddr),
        .o_rdata (rdata)
    );

    always #(WCLK_HALF) wclk = ~wclk;
    always #(RCLK_HALF) rclk = ~rclk;

    // RGB332 index -> RGB444, each channel widened by repeating its top bits.
    function [11:0] rgb332;
        input [7:0] c;
        reg   [3:0] r, g, b;
        begin
            r = {c[7:5], c[7]};
            g = {c[4:2], c[4]};
            b = {c[1:0], c[1:0]};
            rgb332 = {r, g, b};
        end
    endfunction

    // Pattern used for the write test: different from every initial value.
    function [11:0] wpat;
        input [7:0] a;
        wpat = ~rgb332(a) ^ {4'h0, a};
    endfunction

    // Present an address after a read-clock edge and return what o_rdata
    // holds after the following edge (1-cycle latency).
    task read;
        input  [7:0]  a;
        output [11:0] d;
        begin
            @(posedge rclk); #1;
            raddr = a;
            @(posedge rclk); #1;
            d = rdata;
        end
    endtask

    task expect_read;
        input [7:0]  a;
        input [11:0] exp;
        input [8*24-1:0] what;
        reg   [11:0] d;
        begin
            read(a, d);
            if (d !== exp) begin
                errors = errors + 1;
                if (errors <= 10)
                    $display("ERROR %0s: index %h read %h, expected %h",
                             what, a, d, exp);
            end
        end
    endtask

    initial begin
        // 1. initial contents
        expect_read(8'hFF, 12'hFFF, "white");
        expect_read(8'hFC, 12'hFF0, "yellow");
        expect_read(8'h1F, 12'h0FF, "cyan");
        expect_read(8'h1C, 12'h0F0, "green");
        expect_read(8'hE3, 12'hF0F, "magenta");
        expect_read(8'hE0, 12'hF00, "red");
        expect_read(8'h03, 12'h00F, "blue");
        expect_read(8'h00, 12'h000, "black");
        for (n = 0; n < 256; n = n + 1)
            expect_read(n[7:0], rgb332(n[7:0]), "initial");
        $display("initial contents checked (256 entries)");

        // 2. latency: o_rdata holds the old value until the next rclk edge,
        //    then shows the new entry right after it
        @(posedge rclk); #1; raddr = 8'h00;
        @(posedge rclk); #1; raddr = 8'hFF;
        @(negedge rclk);
        if (rdata !== 12'h000) begin
            errors = errors + 1;
            $display("ERROR latency: o_rdata %h changed before rclk edge", rdata);
        end
        @(posedge rclk); #1;
        if (rdata !== 12'hFFF) begin
            errors = errors + 1;
            $display("ERROR latency: o_rdata %h one edge after address, expected FFF",
                     rdata);
        end
        $display("read latency checked (1 rclk)");

        // 3. i_we = 0: drive address/data for every entry, nothing changes
        for (n = 0; n < 256; n = n + 1) begin
            @(posedge wclk); #1;
            we = 1'b0; waddr = n[7:0]; wdata = wpat(n[7:0]);
        end
        for (n = 0; n < 256; n = n + 1)
            expect_read(n[7:0], rgb332(n[7:0]), "we=0");
        $display("i_we=0 leaves contents unchanged");

        // 4. write all 256 on wclk, read back on rclk
        for (n = 0; n < 256; n = n + 1) begin
            @(posedge wclk); #1;
            we = 1'b1; waddr = n[7:0]; wdata = wpat(n[7:0]);
        end
        @(posedge wclk); #1; we = 1'b0;
        for (n = 0; n < 256; n = n + 1)
            expect_read(n[7:0], wpat(n[7:0]), "write");
        $display("write/read-back checked (256 entries)");

        if (errors == 0) $display("TEST PASSED");
        else             $display("TEST FAILED (%0d errors)", errors);
        $finish;
    end

endmodule
