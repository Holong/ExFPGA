`timescale 1ns / 1ps

// Two-flop synchronizer for a single slow level signal into i_clk's domain.
// i_d must come straight from a flop (or a pad), not from combinational logic.
module sync_2ff (
    input  wire i_clk,
    input  wire i_d,
    output wire o_q
);

    (* ASYNC_REG = "TRUE" *) reg [1:0] sync = 2'b00;

    always @(posedge i_clk)
        sync <= {sync[0], i_d};

    assign o_q = sync[1];

endmodule
