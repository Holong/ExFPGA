`timescale 1ns / 1ps

// 4x nearest-neighbour scaler address: screen (h, v) -> frame buffer
// address (v/4)*320 + h/4, with no multiplier or divider.
//   - x = h/4: h_cnt[1:0] is the 0..3 repeat counter, so x is h_cnt[10:2].
//   - line base = (v/4)*320 is accumulated: +320 after every 4th line,
//     back to 0 after the last active line.
// o_addr is combinational from the registered counters (0 cycles of
// latency), so it lines up with o_h_cnt/o_v_cnt of vga_timing. Outside the
// active area x is forced to 0, so the address never leaves 0..57599.
module vga_scaler (
    input  wire        i_clk,
    input  wire        i_rst,
    input  wire [10:0] i_h_cnt,
    input  wire [9:0]  i_v_cnt,
    output wire [15:0] o_addr
);

    localparam H_ACTIVE = 1280;
    localparam V_ACTIVE = 720;
    localparam FB_W     = 16'd320;

    reg [15:0] line_base;   // (v_cnt / 4) * 320 for the current line

    // Update once per line, at the first blanking pixel (h_cnt == 1280),
    // after the last use of line_base in the line and before the next one.
    always @(posedge i_clk or posedge i_rst)
        if (i_rst)
            line_base <= 16'd0;
        else if (i_h_cnt == H_ACTIVE) begin
            if (i_v_cnt >= V_ACTIVE - 1)
                line_base <= 16'd0;
            else if (i_v_cnt[1:0] == 2'd3)
                line_base <= line_base + FB_W;
        end

    wire [8:0] x = (i_h_cnt < H_ACTIVE) ? i_h_cnt[10:2] : 9'd0;

    assign o_addr = line_base + {7'd0, x};

endmodule
