`timescale 1ns / 1ps

// Emits a one-cycle pulse on o_tick every DIV clock cycles (DIV >= 2).
module tick_gen #(
    parameter DIV = 100000000
) (
    input  wire i_clk,
    input  wire i_rst,
    output reg  o_tick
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

    localparam W = clog2(DIV);
    localparam [W-1:0] LAST = DIV - 1;

    reg [W-1:0] cnt;

    always @(posedge i_clk) begin
        if (i_rst) begin
            cnt    <= {W{1'b0}};
            o_tick <= 1'b0;
        end else if (cnt == LAST) begin
            cnt    <= {W{1'b0}};
            o_tick <= 1'b1;
        end else begin
            cnt    <= cnt + 1'b1;
            o_tick <= 1'b0;
        end
    end

endmodule
