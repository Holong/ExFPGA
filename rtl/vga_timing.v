`timescale 1ns / 1ps

// 1280x720@60Hz (VESA DMT / CEA-861) timing generator, one count per pixel clock.
// Counters run active -> front porch -> sync -> back porch, starting at 0;
// o_v_cnt advances when o_h_cnt wraps from 1649 to 0.
// Every output is a register, and the flags always describe the current
// (o_h_cnt, o_v_cnt): they are computed from the next counter values.
// Reset is asynchronous so it takes effect even while the pixel clock is
// stopped (the MMCM is held in reset). It puts the counters at (0, 0) and
// the flags at their (0, 0) values, so o_de is HIGH during reset: the
// output stage must blank RGB with its own reset, not with o_de alone.
module vga_timing (
    input  wire        i_clk,
    input  wire        i_rst,
    output reg  [10:0] o_h_cnt,
    output reg  [9:0]  o_v_cnt,
    output reg         o_hsync,   // active-high
    output reg         o_vsync,   // active-high
    output reg         o_de,      // h_cnt < 1280 && v_cnt < 720
    output reg         o_vblank   // v_cnt >= 720
);

    localparam H_ACTIVE = 1280;
    localparam H_FP     = 110;
    localparam H_SYNC   = 40;
    localparam H_BP     = 220;
    localparam H_TOTAL  = H_ACTIVE + H_FP + H_SYNC + H_BP;  // 1650

    localparam V_ACTIVE = 720;
    localparam V_FP     = 5;
    localparam V_SYNC   = 5;
    localparam V_BP     = 20;
    localparam V_TOTAL  = V_ACTIVE + V_FP + V_SYNC + V_BP;  // 750

    localparam H_SYNC_START = H_ACTIVE + H_FP;              // 1390
    localparam H_SYNC_END   = H_SYNC_START + H_SYNC;        // 1430, exclusive
    localparam V_SYNC_START = V_ACTIVE + V_FP;              // 725
    localparam V_SYNC_END   = V_SYNC_START + V_SYNC;        // 730, exclusive

    wire        h_last = (o_h_cnt == H_TOTAL - 1);
    wire        v_last = (o_v_cnt == V_TOTAL - 1);
    wire [10:0] h_nxt  = h_last ? 11'd0 : o_h_cnt + 11'd1;
    wire [9:0]  v_nxt  = !h_last ? o_v_cnt :
                         v_last  ? 10'd0   : o_v_cnt + 10'd1;

    always @(posedge i_clk or posedge i_rst)
        if (i_rst) begin
            o_h_cnt  <= 11'd0;
            o_v_cnt  <= 10'd0;
            o_hsync  <= 1'b0;
            o_vsync  <= 1'b0;
            o_de     <= 1'b1;
            o_vblank <= 1'b0;
        end else begin
            o_h_cnt  <= h_nxt;
            o_v_cnt  <= v_nxt;
            o_hsync  <= (h_nxt >= H_SYNC_START && h_nxt < H_SYNC_END);
            o_vsync  <= (v_nxt >= V_SYNC_START && v_nxt < V_SYNC_END);
            o_de     <= (h_nxt < H_ACTIVE) && (v_nxt < V_ACTIVE);
            o_vblank <= (v_nxt >= V_ACTIVE);
        end

endmodule
