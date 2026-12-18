`timescale 1ns / 1ps

// BCD hours:minutes:seconds counter, 00:00:00 to 23:59:59.
// Advances by one second on each i_tick pulse.
module hms_counter (
    input  wire       i_clk,
    input  wire       i_rst,
    input  wire       i_tick,
    output reg  [3:0] o_sec_ones,
    output reg  [3:0] o_sec_tens,
    output reg  [3:0] o_min_ones,
    output reg  [3:0] o_min_tens,
    output reg  [3:0] o_hour_ones,
    output reg  [3:0] o_hour_tens
);

    always @(posedge i_clk) begin
        if (i_rst) begin
            o_sec_ones  <= 4'd0;
            o_sec_tens  <= 4'd0;
            o_min_ones  <= 4'd0;
            o_min_tens  <= 4'd0;
            o_hour_ones <= 4'd0;
            o_hour_tens <= 4'd0;
        end else if (i_tick) begin
            if (o_sec_ones != 4'd9) begin
                o_sec_ones <= o_sec_ones + 1'b1;
            end else begin
                o_sec_ones <= 4'd0;
                if (o_sec_tens != 4'd5) begin
                    o_sec_tens <= o_sec_tens + 1'b1;
                end else begin
                    o_sec_tens <= 4'd0;
                    if (o_min_ones != 4'd9) begin
                        o_min_ones <= o_min_ones + 1'b1;
                    end else begin
                        o_min_ones <= 4'd0;
                        if (o_min_tens != 4'd5) begin
                            o_min_tens <= o_min_tens + 1'b1;
                        end else begin
                            o_min_tens <= 4'd0;
                            if (o_hour_tens == 4'd2 && o_hour_ones == 4'd3) begin
                                o_hour_ones <= 4'd0;
                                o_hour_tens <= 4'd0;
                            end else if (o_hour_ones == 4'd9) begin
                                o_hour_ones <= 4'd0;
                                o_hour_tens <= o_hour_tens + 1'b1;
                            end else begin
                                o_hour_ones <= o_hour_ones + 1'b1;
                            end
                        end
                    end
                end
            end
        end
    end

endmodule
