## Pin constraints for uart_loopback_top (Nexys4-DDR).
## Lines taken from the Digilent master XDC (constraints.xdc).

## Configuration Bank Voltage
set_property CFGBVS VCCO			[current_design]
set_property CONFIG_VOLTAGE 3.3		[current_design]

## Clock signal
set_property -dict { PACKAGE_PIN E3    IOSTANDARD LVCMOS33 } [get_ports { i_xtal }]; #IO_L12P_T1_MRCC_35 Sch=clk100mhz
create_clock -add -name sys_clk_pin 	-period 10.00 -waveform {0 5} [get_ports 	{i_xtal}];

## Buttons
set_property -dict { PACKAGE_PIN N17   IOSTANDARD LVCMOS33 } [get_ports { i_rst }]; #IO_L9P_T1_DQS_14 Sch=btnc

## USB-RS232 Interface
## Schematic names are from the PC's view: uart_txd_in is the FPGA's RX input.
set_property -dict { PACKAGE_PIN C4    IOSTANDARD LVCMOS33 } [get_ports { i_uart_rx }]; #IO_L7P_T1_AD6P_35 Sch=uart_txd_in
set_property -dict { PACKAGE_PIN D4    IOSTANDARD LVCMOS33 } [get_ports { o_uart_tx }]; #IO_L11N_T1_SRCC_35 Sch=uart_rxd_out

## Asynchronous I/O: no timing relationship to sys_clk_pin.
## Inputs pass through 2-FF synchronizers in the RTL; the UART output
## changes once per bit (~8.7 us at 115200), far slower than the clock.
set_false_path -from [get_ports { i_rst i_uart_rx }]
set_false_path -to   [get_ports { o_uart_tx }]
