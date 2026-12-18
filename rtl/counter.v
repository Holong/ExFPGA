`timescale 1ns / 1ps

// WIDTH-bit up counter with synchronous active-high reset and count enable.
module counter #(
    parameter WIDTH = 4
) (
    input  wire             i_clk,
    input  wire             i_rst,
    input  wire             i_en,
    output reg  [WIDTH-1:0] o_cnt
);

    always @(posedge i_clk) begin
        if (i_rst)
            o_cnt <= {WIDTH{1'b0}};
        else if (i_en)
            o_cnt <= o_cnt + 1'b1;
    end

endmodule
