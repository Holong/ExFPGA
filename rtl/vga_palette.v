`timescale 1ns / 1ps

// 256-entry palette: 8-bit index -> RGB444 ({R,G,B}, 4 bits each).
// Write on i_wclk, registered read on i_rclk (1-cycle latency).
// Initial contents decode the index as RGB332 (RRRGGGBB), each channel
// widened to 4 bits by repeating its top bits, so 8'hFF is white.
// Reset does not change the contents.
module vga_palette (
    input  wire        i_wclk,
    input  wire        i_we,
    input  wire [7:0]  i_waddr,
    input  wire [11:0] i_wdata,
    input  wire        i_rclk,
    input  wire [7:0]  i_raddr,
    output reg  [11:0] o_rdata
);

    // Block RAM: write and read clocks differ, and distributed RAM would put
    // a timed path between the two domains (write -> read register).
    (* ram_style = "block" *) reg [11:0] mem [0:255];

    integer   i;
    reg [7:0] c;
    initial
        for (i = 0; i < 256; i = i + 1) begin
            c      = i[7:0];
            mem[i] = {c[7:5], c[7], c[4:2], c[4], c[1:0], c[1:0]};
        end

    always @(posedge i_wclk)
        if (i_we)
            mem[i_waddr] <= i_wdata;

    always @(posedge i_rclk)
        o_rdata <= mem[i_raddr];

endmodule
