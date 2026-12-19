`timescale 1ns / 1ps

// UART transmitter, 8N1 (8 data bits LSB first, no parity, 1 stop bit).
// When idle (o_busy low), a one-clock i_valid pulse starts sending i_data.
// o_busy stays high until the stop bit has been fully sent.
module uart_tx #(
    parameter CLK_FREQ = 100000000,  // i_clk cycles per second
    parameter BAUD     = 115200
) (
    input  wire       i_clk,
    input  wire       i_rst,
    input  wire [7:0] i_data,
    input  wire       i_valid,
    output reg        o_tx,
    output reg        o_busy
);

    function integer clog2;
        input integer value;
        integer v;
        begin
            v     = value - 1;
            clog2 = 0;
            while (v > 0) begin
                clog2 = clog2 + 1;
                v     = v >> 1;
            end
        end
    endfunction

    localparam integer CLKS_PER_BIT = (CLK_FREQ + BAUD / 2) / BAUD;  // rounded
    localparam integer W            = clog2(CLKS_PER_BIT);
    localparam integer LAST_I       = CLKS_PER_BIT - 1;
    localparam [W-1:0] LAST         = LAST_I[W-1:0];

    reg [W-1:0] cnt;
    reg [3:0]   nbit;   // bit being sent: 0 start, 1-8 data, 9 stop
    reg [8:0]   shreg;  // bits still to send after the current one

    always @(posedge i_clk) begin
        if (i_rst) begin
            o_tx   <= 1'b1;
            o_busy <= 1'b0;
            cnt    <= {W{1'b0}};
            nbit   <= 4'd0;
            shreg  <= 9'h1ff;
        end else if (!o_busy) begin
            if (i_valid) begin
                o_tx   <= 1'b0;             // start bit
                shreg  <= {1'b1, i_data};   // stop bit, data
                o_busy <= 1'b1;
                cnt    <= {W{1'b0}};
                nbit   <= 4'd0;
            end
        end else if (cnt == LAST) begin
            cnt <= {W{1'b0}};
            if (nbit == 4'd9) begin
                o_busy <= 1'b0;             // stop bit done; o_tx stays high
            end else begin
                o_tx  <= shreg[0];
                shreg <= {1'b1, shreg[8:1]};
                nbit  <= nbit + 1'b1;
            end
        end else begin
            cnt <= cnt + 1'b1;
        end
    end

endmodule
