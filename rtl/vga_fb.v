`timescale 1ns / 1ps

// 320x180 8bpp frame buffer: simple dual-port block RAM, write on i_wclk,
// registered read on i_rclk (1-cycle latency). Writes to addresses outside
// 0..57599 are ignored. Contents start at 0 and are not touched by reset.
// The read value for a same-address read/write collision is undefined.
module vga_fb (
    input  wire        i_wclk,
    input  wire        i_we,
    input  wire [15:0] i_waddr,
    input  wire [7:0]  i_wdata,
    input  wire        i_rclk,
    input  wire [15:0] i_raddr,
    output reg  [7:0]  o_rdata
);

    localparam DEPTH = 57600;

    (* ram_style = "block" *) reg [7:0] mem [0:DEPTH-1];

    integer i;
    initial
        for (i = 0; i < DEPTH; i = i + 1)
            mem[i] = 8'd0;

    always @(posedge i_wclk)
        if (i_we && i_waddr < DEPTH)
            mem[i_waddr] <= i_wdata;

    always @(posedge i_rclk)
        o_rdata <= mem[i_raddr];

endmodule
