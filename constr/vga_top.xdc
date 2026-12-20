## Pin constraints for vga_top (Nexys4-DDR).
## Lines taken from the Digilent master XDC (constraints.xdc).

## Configuration Bank Voltage
set_property CFGBVS VCCO			[current_design]
set_property CONFIG_VOLTAGE 3.3		[current_design]

## Clock signal (pix_clk is derived from it by the MMCM automatically)
set_property -dict { PACKAGE_PIN E3    IOSTANDARD LVCMOS33 } [get_ports { i_xtal }]; #IO_L12P_T1_MRCC_35 Sch=clk100mhz
create_clock -add -name sys_clk_pin 	-period 10.00 -waveform {0 5} [get_ports 	{i_xtal}];

## Switches
set_property -dict { PACKAGE_PIN J15   IOSTANDARD LVCMOS33 } [get_ports { i_sw0 }]; #IO_L24N_T3_RS0_15 Sch=sw[0]

## Buttons
set_property -dict { PACKAGE_PIN N17   IOSTANDARD LVCMOS33 } [get_ports { i_rst }]; #IO_L9P_T1_DQS_14 Sch=btnc

## VGA Connector
set_property -dict { PACKAGE_PIN A3    IOSTANDARD LVCMOS33 } [get_ports { o_vga_r[0] }]; #IO_L8N_T1_AD14N_35 Sch=vga_r[0]
set_property -dict { PACKAGE_PIN B4    IOSTANDARD LVCMOS33 } [get_ports { o_vga_r[1] }]; #IO_L7N_T1_AD6N_35 Sch=vga_r[1]
set_property -dict { PACKAGE_PIN C5    IOSTANDARD LVCMOS33 } [get_ports { o_vga_r[2] }]; #IO_L1N_T0_AD4N_35 Sch=vga_r[2]
set_property -dict { PACKAGE_PIN A4    IOSTANDARD LVCMOS33 } [get_ports { o_vga_r[3] }]; #IO_L8P_T1_AD14P_35 Sch=vga_r[3]

set_property -dict { PACKAGE_PIN C6    IOSTANDARD LVCMOS33 } [get_ports { o_vga_g[0] }]; #IO_L1P_T0_AD4P_35 Sch=vga_g[0]
set_property -dict { PACKAGE_PIN A5    IOSTANDARD LVCMOS33 } [get_ports { o_vga_g[1] }]; #IO_L3N_T0_DQS_AD5N_35 Sch=vga_g[1]
set_property -dict { PACKAGE_PIN B6    IOSTANDARD LVCMOS33 } [get_ports { o_vga_g[2] }]; #IO_L2N_T0_AD12N_35 Sch=vga_g[2]
set_property -dict { PACKAGE_PIN A6    IOSTANDARD LVCMOS33 } [get_ports { o_vga_g[3] }]; #IO_L3P_T0_DQS_AD5P_35 Sch=vga_g[3]

set_property -dict { PACKAGE_PIN B7    IOSTANDARD LVCMOS33 } [get_ports { o_vga_b[0] }]; #IO_L2P_T0_AD12P_35 Sch=vga_b[0]
set_property -dict { PACKAGE_PIN C7    IOSTANDARD LVCMOS33 } [get_ports { o_vga_b[1] }]; #IO_L4N_T0_35 Sch=vga_b[1]
set_property -dict { PACKAGE_PIN D7    IOSTANDARD LVCMOS33 } [get_ports { o_vga_b[2] }]; #IO_L6N_T0_VREF_35 Sch=vga_b[2]
set_property -dict { PACKAGE_PIN D8    IOSTANDARD LVCMOS33 } [get_ports { o_vga_b[3] }]; #IO_L4P_T0_35 Sch=vga_b[3]

set_property -dict { PACKAGE_PIN B11   IOSTANDARD LVCMOS33 } [get_ports { o_hsync }]; #IO_L4P_T0_15 Sch=vga_hs
set_property -dict { PACKAGE_PIN B12   IOSTANDARD LVCMOS33 } [get_ports { o_vsync }]; #IO_L3N_T0_DQS_AD1N_15 Sch=vga_vs

## VGA outputs: put the output registers in the IOBs so all 14 pins switch
## together (minimal skew between colour bits and syncs).
set_property IOB TRUE [get_ports { o_vga_r[*] o_vga_g[*] o_vga_b[*] o_hsync o_vsync }]

## Asynchronous I/O: no timing relationship to any clock.
## i_rst only drives the MMCM reset and the asynchronous set of the reset
## synchronizers. i_sw0 is a slide switch that goes straight into a 2FF
## synchronizer (u_sync_sw0). The VGA pins drive a resistor DAC and the
## monitor has no clock to sample against, so there is no output timing.
set_false_path -from [get_ports { i_rst i_sw0 }]
set_false_path -to   [get_ports { o_vga_r[*] o_vga_g[*] o_vga_b[*] o_hsync o_vsync }]

## Clock domain crossing pix_clk -> clk: vblank into its 2FF synchronizer
## (docs/vga_spec.md §작업 규칙 exception). The two clocks are related
## (pix_clk comes from i_xtal), so without this Vivado would time the path
## against the closest edge pair (~34 ps) and fail. -datapath_only drops the
## clock relationship but still limits the route to one clk period, leaving
## the synchronizer most of a cycle to resolve.
set_max_delay -datapath_only 10.0 \
    -from [get_cells { u_vga_core/u_vga_timing/o_vblank_reg }] \
    -to   [get_cells { u_vga_core/u_sync_vblank/sync_reg[0] }]
