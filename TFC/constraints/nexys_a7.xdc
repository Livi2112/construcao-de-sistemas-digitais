## Nexys A7-100T
set_property -dict {PACKAGE_PIN E3  IOSTANDARD LVCMOS33} [get_ports clock]
create_clock -period 10.000 -name sys_clk [get_ports clock]

# Reset: botao central (BTNC), ativo em 1
set_property -dict {PACKAGE_PIN N17 IOSTANDARD LVCMOS33} [get_ports reset]

# Teclado (USB HID como PS/2)
set_property -dict {PACKAGE_PIN F4  IOSTANDARD LVCMOS33 PULLUP true} [get_ports ps2_clk]
set_property -dict {PACKAGE_PIN B2  IOSTANDARD LVCMOS33 PULLUP true} [get_ports ps2_data]

# Sensor ADT7420
set_property -dict {PACKAGE_PIN C14 IOSTANDARD LVCMOS33 PULLUP true} [get_ports i2c_scl]
set_property -dict {PACKAGE_PIN C15 IOSTANDARD LVCMOS33 PULLUP true} [get_ports i2c_sda]

# UART (FPGA -> PC)
set_property -dict {PACKAGE_PIN D4  IOSTANDARD LVCMOS33} [get_ports uart_txd]

# 7 segmentos: display = {DP,CG,CF,CE,CD,CC,CB,CA}
set_property -dict {PACKAGE_PIN T10 IOSTANDARD LVCMOS33} [get_ports {display[0]}]
set_property -dict {PACKAGE_PIN R10 IOSTANDARD LVCMOS33} [get_ports {display[1]}]
set_property -dict {PACKAGE_PIN K16 IOSTANDARD LVCMOS33} [get_ports {display[2]}]
set_property -dict {PACKAGE_PIN K13 IOSTANDARD LVCMOS33} [get_ports {display[3]}]
set_property -dict {PACKAGE_PIN P15 IOSTANDARD LVCMOS33} [get_ports {display[4]}]
set_property -dict {PACKAGE_PIN T11 IOSTANDARD LVCMOS33} [get_ports {display[5]}]
set_property -dict {PACKAGE_PIN L18 IOSTANDARD LVCMOS33} [get_ports {display[6]}]
set_property -dict {PACKAGE_PIN H15 IOSTANDARD LVCMOS33} [get_ports {display[7]}]
set_property -dict {PACKAGE_PIN J17 IOSTANDARD LVCMOS33} [get_ports {display_en[0]}]
set_property -dict {PACKAGE_PIN J18 IOSTANDARD LVCMOS33} [get_ports {display_en[1]}]
set_property -dict {PACKAGE_PIN T9 IOSTANDARD LVCMOS33} [get_ports {display_en[2]}]
set_property -dict {PACKAGE_PIN J14 IOSTANDARD LVCMOS33} [get_ports {display_en[3]}]
set_property -dict {PACKAGE_PIN P14 IOSTANDARD LVCMOS33} [get_ports {display_en[4]}]
set_property -dict {PACKAGE_PIN T14 IOSTANDARD LVCMOS33} [get_ports {display_en[5]}]
set_property -dict {PACKAGE_PIN K2 IOSTANDARD LVCMOS33} [get_ports {display_en[6]}]
set_property -dict {PACKAGE_PIN U13 IOSTANDARD LVCMOS33} [get_ports {display_en[7]}]
