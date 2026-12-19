`timescale 1ns / 1ps

// Self-checking testbench for uart_loopback_top (115200 8N1, 100 MHz).
// Drives serial bytes into i_uart_rx, decodes o_uart_tx, and checks that
// every byte comes back once and in order:
//   1. single bytes with idle gaps
//   2. back-to-back bytes at the nominal baud rate
//   3. back-to-back bytes from a sender 1% faster (uses the one-byte buffer)
//   4. a glitch shorter than half a bit must not produce a byte
module tb_uart_loopback;

    localparam CLK_FREQ   = 100000000;
    localparam BAUD       = 115200;
    localparam CLK_PERIOD = 10;
    localparam real BIT_NS = 1.0e9 / BAUD;                      // ideal sender
    localparam real TX_BIT_NS =
        CLK_PERIOD * ((CLK_FREQ + BAUD / 2) / BAUD);            // DUT TX bit

    reg  clk = 1'b0;
    reg  rst = 1'b1;
    reg  rx  = 1'b1;
    wire tx;

    reg  [7:0] exp_q [0:63];
    reg  [7:0] got_q [0:63];
    integer    exp_wr = 0;
    integer    got    = 0;
    integer    errors = 0;
    integer    i;

    uart_loopback_top #(
        .CLK_FREQ (CLK_FREQ),
        .BAUD     (BAUD)
    ) u_dut (
        .i_xtal    (clk),
        .i_rst     (rst),
        .i_uart_rx (rx),
        .o_uart_tx (tx)
    );

    always #(CLK_PERIOD / 2) clk = ~clk;

    // Printable ASCII as itself, anything else as '.'.
    function [7:0] printable;
        input [7:0] c;
        printable = (c >= 8'h20 && c <= 8'h7e) ? c : ".";
    endfunction

    // Send one 8N1 frame with the given bit time and record it as expected.
    task send_byte;
        input [7:0] data;
        input real  bit_ns;
        integer b;
        begin
            $display("%10.1f us  SEND #%0d  0x%02h '%c'",
                     $realtime / 1000.0, exp_wr, data, printable(data));
            exp_q[exp_wr] = data;
            exp_wr = exp_wr + 1;
            rx = 1'b0;
            #(bit_ns);
            for (b = 0; b < 8; b = b + 1) begin
                rx = data[b];
                #(bit_ns);
            end
            rx = 1'b1;
            #(bit_ns);
        end
    endtask

    // Decode frames on the DUT's TX line, sampling in the middle of each bit.
    reg [7:0] rx_byte;
    integer   k;

    always begin
        @(negedge tx);
        #(TX_BIT_NS / 2);
        if (tx !== 1'b0) begin
            $display("ERROR: false start bit on tx at %0t", $time);
            errors = errors + 1;
        end
        for (k = 0; k < 8; k = k + 1) begin
            #(TX_BIT_NS);
            rx_byte[k] = tx;
        end
        #(TX_BIT_NS);
        if (tx !== 1'b1) begin
            $display("ERROR: bad stop bit on tx at %0t", $time);
            errors = errors + 1;
        end
        if (got < 64)
            got_q[got] = rx_byte;
        if (got >= exp_wr) begin
            $display("%10.1f us  RECV #%0d  0x%02h '%c'  ERROR: unexpected byte",
                     $realtime / 1000.0, got, rx_byte, printable(rx_byte));
            errors = errors + 1;
        end else if (rx_byte !== exp_q[got]) begin
            $display("%10.1f us  RECV #%0d  0x%02h '%c'  ERROR: expected 0x%02h",
                     $realtime / 1000.0, got, rx_byte, printable(rx_byte), exp_q[got]);
            errors = errors + 1;
        end else begin
            $display("%10.1f us  RECV #%0d  0x%02h '%c'  OK",
                     $realtime / 1000.0, got, rx_byte, printable(rx_byte));
        end
        got = got + 1;
    end

    initial begin
        repeat (10) @(posedge clk);
        rst = 1'b0;
        repeat (10) @(posedge clk);

        // 1. single bytes with idle gaps
        $display("--- 1. single bytes with idle gaps");
        send_byte(8'h55, BIT_NS); #(BIT_NS * 15);
        send_byte(8'h00, BIT_NS); #(BIT_NS * 15);
        send_byte(8'hff, BIT_NS); #(BIT_NS * 15);
        send_byte(8'ha5, BIT_NS); #(BIT_NS * 15);

        // 2. back-to-back at the nominal rate
        $display("--- 2. back-to-back bytes at the nominal rate");
        for (i = 0; i < 16; i = i + 1)
            send_byte(i * 8'h11 + 8'h03, BIT_NS);
        #(BIT_NS * 30);

        // 3. back-to-back from a sender 1% faster
        $display("--- 3. back-to-back bytes from a sender 1%% faster");
        for (i = 0; i < 16; i = i + 1)
            send_byte(8'hf0 - i * 8'h0d, BIT_NS * 0.99);
        #(BIT_NS * 30);

        // 4. a glitch of a quarter bit must be ignored
        $display("--- 4. quarter-bit glitch on rx (no byte expected)");
        rx = 1'b0;
        #(BIT_NS / 4);
        rx = 1'b1;
        #(BIT_NS * 30);

        $display("--- summary");
        $write("SENT (%0d):", exp_wr);
        for (i = 0; i < exp_wr; i = i + 1)
            $write(" %02h", exp_q[i]);
        $write("\nRECV (%0d):", got);
        for (i = 0; i < got && i < 64; i = i + 1)
            $write(" %02h", got_q[i]);
        $write("\n");

        if (got != exp_wr) begin
            $display("ERROR: received %0d bytes, expected %0d", got, exp_wr);
            errors = errors + 1;
        end

        if (errors == 0)
            $display("TEST PASSED (%0d bytes looped back)", got);
        else
            $display("TEST FAILED (%0d errors)", errors);
        $finish;
    end

endmodule
