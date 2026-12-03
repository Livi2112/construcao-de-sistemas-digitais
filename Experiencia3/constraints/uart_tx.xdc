## Prof. Marlon Moraes
## marlon.moraes@pucrs.br
## Nexys A7

set_property -dict { PACKAGE_PIN E3   IOSTANDARD LVCMOS33 } 		[get_ports { clock }];
create_clock -add -name clock_master -period 10.00 -waveform {0 5} 	[get_ports { clock }];

set_property -dict { PACKAGE_PIN N17   IOSTANDARD LVCMOS33 } [get_ports { reset }];
set_property -dict { PACKAGE_PIN F4 IOSTANDARD LVCMOS33 PULLUP true } [get_ports { ps2_clk }];
set_property -dict { PACKAGE_PIN B2 IOSTANDARD LVCMOS33 PULLUP true } [get_ports { ps2_data }];

# Mapeamento do sinal tx_data para o pino de recepção (RXD) do FT2232
# (A FPGA envia no tx_data e o conversor USB/FT2232 recebe no pino D4)
set_property PACKAGE_PIN D4 [get_ports tx_data]
set_property IOSTANDARD LVCMOS33 [get_ports tx_data]

# Mapeamento do sinal tx_done (exemplo utilizando um LED da placa, pino U16)
# IMPORTANTE: Altere "U16" para o pino do LED desejado na sua placa.
set_property PACKAGE_PIN U16 [get_ports tx_done]
set_property IOSTANDARD LVCMOS33 [get_ports tx_done]


