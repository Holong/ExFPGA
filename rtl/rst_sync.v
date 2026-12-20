`timescale 1ns / 1ps

// Reset synchronizer: asserts o_rst asynchronously when i_rst_async goes high,
// releases it synchronously to i_clk two clock edges after i_rst_async falls.
module rst_sync (
    input  wire i_clk,
    input  wire i_rst_async,
    output wire o_rst
);

    (* ASYNC_REG = "TRUE" *) reg [1:0] sync;

    always @(posedge i_clk or posedge i_rst_async)
        if (i_rst_async)
            sync <= 2'b11;
        else
            sync <= {sync[0], 1'b0};

    assign o_rst = sync[1];

endmodule
