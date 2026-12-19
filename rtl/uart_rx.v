`timescale 1ns / 1ps

// UART receiver, 8N1 (8 data bits LSB first, no parity, 1 stop bit).
// Samples each bit at its middle. o_valid pulses for one clock with the
// received byte on o_data; a frame whose stop bit is 0 is dropped.
module uart_rx #(
    parameter CLK_FREQ = 100000000,  // i_clk cycles per second
    parameter BAUD     = 115200
) (
    input  wire       i_clk,
    input  wire       i_rst,
    input  wire       i_rx,
    output reg  [7:0] o_data,
    output reg        o_valid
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
    localparam integer HALF_I       = CLKS_PER_BIT / 2 - 1;
    localparam [W-1:0] LAST         = LAST_I[W-1:0];
    localparam [W-1:0] HALF         = HALF_I[W-1:0];

    localparam [1:0] S_IDLE  = 2'd0,
                     S_START = 2'd1,
                     S_DATA  = 2'd2,
                     S_STOP  = 2'd3;

    // Synchronize the asynchronous serial input; the line idles high.
    reg  [1:0] rx_sync;
    wire       rx = rx_sync[1];

    always @(posedge i_clk) begin
        if (i_rst)
            rx_sync <= 2'b11;
        else
            rx_sync <= {rx_sync[0], i_rx};
    end

    reg [1:0]   state;
    reg [W-1:0] cnt;
    reg [2:0]   nbit;
    reg [7:0]   shreg;

    always @(posedge i_clk) begin
        if (i_rst) begin
            state   <= S_IDLE;
            cnt     <= {W{1'b0}};
            nbit    <= 3'd0;
            shreg   <= 8'd0;
            o_data  <= 8'd0;
            o_valid <= 1'b0;
        end else begin
            o_valid <= 1'b0;
            case (state)
                S_IDLE: begin
                    cnt <= {W{1'b0}};
                    if (!rx)
                        state <= S_START;
                end
                // Wait half a bit, then confirm the start bit is still low.
                S_START: begin
                    if (cnt == HALF) begin
                        cnt  <= {W{1'b0}};
                        nbit <= 3'd0;
                        state <= rx ? S_IDLE : S_DATA;
                    end else begin
                        cnt <= cnt + 1'b1;
                    end
                end
                S_DATA: begin
                    if (cnt == LAST) begin
                        cnt   <= {W{1'b0}};
                        shreg <= {rx, shreg[7:1]};
                        nbit  <= nbit + 1'b1;
                        if (nbit == 3'd7)
                            state <= S_STOP;
                    end else begin
                        cnt <= cnt + 1'b1;
                    end
                end
                // Sample the stop bit, then return to idle at its middle so
                // the next start bit is not missed.
                S_STOP: begin
                    if (cnt == LAST) begin
                        cnt   <= {W{1'b0}};
                        state <= S_IDLE;
                        if (rx) begin
                            o_data  <= shreg;
                            o_valid <= 1'b1;
                        end
                    end else begin
                        cnt <= cnt + 1'b1;
                    end
                end
            endcase
        end
    end

endmodule
