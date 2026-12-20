`timescale 1ns / 1ps

// Lint-only black box for the Xilinx BUFG primitive (Verilator).
// Simulation uses the real model from unisims_ver; never compile this file.
module BUFG (
    output O,
    input  I
);
    assign O = I;
endmodule
