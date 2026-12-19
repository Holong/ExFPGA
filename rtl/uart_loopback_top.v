`timescale 1ns / 1ps

// Nexys4-DDR top: UART loopback over the USB-UART bridge.
// Every byte received on i_uart_rx is sent back on o_uart_tx (8N1).
// A one-byte buffer holds a received byte while the transmitter is busy,
// so back-to-back bytes survive a sender slightly faster than our TX.
module uart_loopback_top #(
    parameter CLK_FREQ = 100000000,  // i_xtal cycles per second
    parameter BAUD     = 115200
) (
    input  wire i_xtal,
    input  wire i_rst,
    input  wire i_uart_rx,
    output wire o_uart_tx
);

    // Synchronize the asynchronous push button to the clock domain.
    reg  [1:0] rst_sync;
    wire       rst = rst_sync[1];

    always @(posedge i_xtal)
        rst_sync <= {rst_sync[0], i_rst};

    wire [7:0] rx_data;
    wire       rx_valid;
    wire       tx_busy;

    reg  [7:0] pend_data;
    reg        pend;
    wire       tx_start = pend && !tx_busy;

    uart_rx #(
        .CLK_FREQ (CLK_FREQ),
        .BAUD     (BAUD)
    ) u_uart_rx (
        .i_clk   (i_xtal),
        .i_rst   (rst),
        .i_rx    (i_uart_rx),
        .o_data  (rx_data),
        .o_valid (rx_valid)
    );

    always @(posedge i_xtal) begin
        if (rst) begin
            pend_data <= 8'd0;
            pend      <= 1'b0;
        end else if (rx_valid) begin
            pend_data <= rx_data;
            pend      <= 1'b1;
        end else if (tx_start) begin
            pend      <= 1'b0;
        end
    end

    uart_tx #(
        .CLK_FREQ (CLK_FREQ),
        .BAUD     (BAUD)
    ) u_uart_tx (
        .i_clk   (i_xtal),
        .i_rst   (rst),
        .i_data  (pend_data),
        .i_valid (tx_start),
        .o_tx    (o_uart_tx),
        .o_busy  (tx_busy)
    );

endmodule
