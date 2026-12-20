`timescale 1ns / 1ps

// Clocks and resets for the VGA controller.
// MMCME2_BASE makes the 74.25 MHz pixel clock from the 100 MHz input:
//   VCO = 100 MHz * 37.125 / 5 = 742.5 MHz, pix_clk = VCO / 10 = 74.25 MHz.
// The MMCM is reset only by i_rst. Each domain gets its own reset, asserted
// asynchronously while i_rst is high or the MMCM is unlocked, and released
// synchronously to that domain's clock.
module vga_clk_rst (
    input  wire i_clk,      // 100 MHz
    input  wire i_rst,      // asynchronous, active-high (BTNC)
    output wire o_pix_clk,  // 74.25 MHz, through BUFG
    output wire o_rst,      // i_clk domain reset
    output wire o_pix_rst   // o_pix_clk domain reset
);

    wire clkfb;
    wire pix_clk_mmcm;
    wire locked;

    /* verilator lint_off PINMISSING */
    MMCME2_BASE #(
        .BANDWIDTH        ("OPTIMIZED"),
        .CLKIN1_PERIOD    (10.0),
        .DIVCLK_DIVIDE    (5),
        .CLKFBOUT_MULT_F  (37.125),
        .CLKOUT0_DIVIDE_F (10.0)
    ) u_mmcm (                      // unused outputs are left unconnected
        .CLKIN1   (i_clk),
        .CLKFBIN  (clkfb),
        .CLKFBOUT (clkfb),
        .CLKOUT0  (pix_clk_mmcm),
        .LOCKED   (locked),
        .PWRDWN   (1'b0),
        .RST      (i_rst)
    );
    /* verilator lint_on PINMISSING */

    BUFG u_bufg (
        .I (pix_clk_mmcm),
        .O (o_pix_clk)
    );

    wire rst_async = i_rst | ~locked;

    rst_sync u_rst_sync_clk (
        .i_clk       (i_clk),
        .i_rst_async (rst_async),
        .o_rst       (o_rst)
    );

    rst_sync u_rst_sync_pix (
        .i_clk       (o_pix_clk),
        .i_rst_async (rst_async),
        .o_rst       (o_pix_rst)
    );

endmodule
