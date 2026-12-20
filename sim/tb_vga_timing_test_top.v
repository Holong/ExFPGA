`timescale 1ns / 1ps

// Pin-level testbench for vga_timing_test_top. Decodes one frame from the
// VGA pins only (sampled on the pixel clock) and checks, against the spec
// timing (docs/vga_spec.md §2) and the test pattern:
//   - 720 visible lines, 5 blank lines before VSync rises, 25 after (5+20)
//   - HSync and VSync are active-high
//   - every visible line starts 220 clocks after HSync falls (back porch)
//     and ends 1280 pixels later
//   - crop ruler: the 8 top and 8 bottom lines are each one solid colour,
//     red / green / blue / yellow / cyan / magenta / white / orange from the edge
//   - other lines start with the white left border (bar colours are not checked)
// Comparisons use !== so a line that was never recorded (x) fails.
module tb_vga_timing_test_top;

    reg        clk = 1'b0;
    reg        rst = 1'b1;
    wire [3:0] r, g, b;
    wire       hs, vs;
    wire [11:0] rgb = {r, g, b};
    wire        pclk = u_dut.pix_clk;

    vga_timing_test_top u_dut (
        .i_xtal  (clk),
        .i_rst   (rst),
        .o_vga_r (r),
        .o_vga_g (g),
        .o_vga_b (b),
        .o_hsync (hs),
        .o_vsync (vs)
    );

    always #5 clk = ~clk;

    // Per line, indexed by k = number of HSync rises (sync starts) since
    // VSync rose. Line v (0..749) ends at HSync rise k = v - 724 (v >= 725)
    // or v + 26.
    integer nz   [0:800];   // non-zero pixels
    integer c0   [0:800];   // colour of the first non-zero pixel
    integer n_c0 [0:800];   // pixels equal to c0
    integer fp   [0:800];   // position of first non-zero pixel after HSync fall
    integer lp   [0:800];   // position of last non-zero pixel

    integer k = -1;         // -1 until the first VSync rise
    integer frames = 0;
    integer p, a_nz, a_c0, a_n, a_fp, a_lp;
    reg     hs_q = 1'b0, vs_q = 1'b0;

    integer errors = 0;
    integer i, v, visible;
    reg [11:0] exp_c;

    always @(posedge pclk) begin
        if (!hs_q && hs) begin                // HSync rise: line ends
            if (k >= 1 && k <= 800) begin
                nz[k] = a_nz; c0[k] = a_c0; n_c0[k] = a_n; fp[k] = a_fp; lp[k] = a_lp;
            end
            if (k >= 0) k = k + 1;
        end
        if (hs_q && !hs) begin                // HSync fall: back porch starts
            p = 0; a_nz = 0; a_c0 = -1; a_n = 0; a_fp = -1; a_lp = -1;
        end
        if (!vs_q && vs) begin                // VSync rise: frame boundary
            frames = frames + 1;
            k = 1;
        end
        if (!hs) begin
            if (rgb != 12'h000) begin
                a_nz = a_nz + 1;
                if (a_c0 < 0) begin a_c0 = rgb; a_fp = p; end
                if (rgb == a_c0) a_n = a_n + 1;
                a_lp = p;
            end
            p = p + 1;
        end
        hs_q = hs;
        vs_q = vs;
    end

    function [11:0] ruler;
        input integer d;
        case (d)
            0: ruler = 12'hF00;  1: ruler = 12'h0F0;  2: ruler = 12'h00F;
            3: ruler = 12'hFF0;  4: ruler = 12'h0FF;  5: ruler = 12'hF0F;
            6: ruler = 12'hFFF;  default: ruler = 12'hF80;
        endcase
    endfunction

    task fail;
        input [8*48-1:0] msg;
        begin
            if (errors < 15)
                $display("  ERROR line v=%0d (k=%0d): %0s  nz=%0d c0=%03h n_c0=%0d first=%0d last=%0d",
                         v, i, msg, nz[i], c0[i], n_c0[i], fp[i], lp[i]);
            errors = errors + 1;
        end
    endtask

    initial begin
        #100 rst = 1'b0;
        wait (frames == 2);   // one complete frame recorded between VSync rises
        $display("%0.3f ms  frame decoded, checking 750 lines", $realtime / 1.0e6);

        visible = 0;
        for (i = 1; i <= 750; i = i + 1) begin
            v = (i <= 25) ? i + 724 : i - 26;
            if (v >= 720) begin
                if (nz[i] !== 0) fail("blank line has pixels");
            end else begin
                visible = visible + 1;
                if (fp[i] !== 220)  fail("first pixel not 220 after HSync fall");
                if (lp[i] !== 1499) fail("last pixel not at h=1279");
                if (v < 8 || v >= 712) begin
                    exp_c = ruler(v < 8 ? v : 719 - v);
                    if (c0[i] !== exp_c || n_c0[i] !== 1280) fail("ruler line wrong");
                end else begin
                    if (c0[i] !== 12'hFFF) fail("left border not white");
                end
            end
            if (v == 0 || v == 719)
                $display("  line v=%0d: colour %03h x %0d pixels, h=%0d..%0d",
                         v, c0[i], n_c0[i], fp[i] - 220, lp[i] - 220);
        end
        $display("  visible lines: %0d (expected 720)", visible);
        if (visible != 720) errors = errors + 1;

        if (errors == 0)
            $display("TEST PASSED");
        else
            $display("TEST FAILED: %0d errors", errors);
        $finish;
    end

endmodule
