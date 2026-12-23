## EGO-XZ7 V1.2, XC7Z020CLG484-1. User inputs use the default 2.5 V VADJ.
set_property -dict { PACKAGE_PIN Y9 IOSTANDARD LVCMOS33 } [get_ports CLK_100M]
create_clock -name clk100 -period 10.000 [get_ports CLK_100M]

set_property -dict { PACKAGE_PIN N15 IOSTANDARD LVCMOS25 } [get_ports BTNL] ;# BTNL
set_property -dict { PACKAGE_PIN R18 IOSTANDARD LVCMOS25 } [get_ports BTNR] ;# BTNR
set_property -dict { PACKAGE_PIN P16 IOSTANDARD LVCMOS25 } [get_ports BTNC] ;# BTNC
set_property -dict { PACKAGE_PIN F22 IOSTANDARD LVCMOS25 } [get_ports SW0]
set_property -dict { PACKAGE_PIN T22 IOSTANDARD LVCMOS33 } [get_ports {LED[0]}]
set_property -dict { PACKAGE_PIN T21 IOSTANDARD LVCMOS33 } [get_ports {LED[1]}]
set_property -dict { PACKAGE_PIN U22 IOSTANDARD LVCMOS33 } [get_ports {LED[2]}]
set_property -dict { PACKAGE_PIN U21 IOSTANDARD LVCMOS33 } [get_ports {LED[3]}]
set_property -dict { PACKAGE_PIN V22 IOSTANDARD LVCMOS33 } [get_ports {LED[4]}]
set_property -dict { PACKAGE_PIN W22 IOSTANDARD LVCMOS33 } [get_ports {LED[5]}]
set_property -dict { PACKAGE_PIN U19 IOSTANDARD LVCMOS33 } [get_ports {LED[6]}]
set_property -dict { PACKAGE_PIN U14 IOSTANDARD LVCMOS33 } [get_ports {LED[7]}]
set_property -dict { PACKAGE_PIN T18 IOSTANDARD LVCMOS25 } [get_ports BTNU]
set_property -dict { PACKAGE_PIN AA21 IOSTANDARD LVCMOS33 } [get_ports {HDMI_D[0]}]
set_property -dict { PACKAGE_PIN AB21 IOSTANDARD LVCMOS33 } [get_ports {HDMI_D[1]}]
set_property -dict { PACKAGE_PIN Y20  IOSTANDARD LVCMOS33 } [get_ports {HDMI_D[2]}]
set_property -dict { PACKAGE_PIN Y21  IOSTANDARD LVCMOS33 } [get_ports {HDMI_D[3]}]
set_property -dict { PACKAGE_PIN AB19 IOSTANDARD LVCMOS33 } [get_ports {HDMI_D[4]}]
set_property -dict { PACKAGE_PIN AB20 IOSTANDARD LVCMOS33 } [get_ports {HDMI_D[5]}]
set_property -dict { PACKAGE_PIN Y19  IOSTANDARD LVCMOS33 } [get_ports {HDMI_D[6]}]
set_property -dict { PACKAGE_PIN AA19 IOSTANDARD LVCMOS33 } [get_ports {HDMI_D[7]}]
set_property -dict { PACKAGE_PIN Y13  IOSTANDARD LVCMOS33 } [get_ports {HDMI_D[8]}]
set_property -dict { PACKAGE_PIN AA13 IOSTANDARD LVCMOS33 } [get_ports {HDMI_D[9]}]
set_property -dict { PACKAGE_PIN AA14 IOSTANDARD LVCMOS33 } [get_ports {HDMI_D[10]}]
set_property -dict { PACKAGE_PIN Y14  IOSTANDARD LVCMOS33 } [get_ports {HDMI_D[11]}]
set_property -dict { PACKAGE_PIN AB15 IOSTANDARD LVCMOS33 } [get_ports {HDMI_D[12]}]
set_property -dict { PACKAGE_PIN AB16 IOSTANDARD LVCMOS33 } [get_ports {HDMI_D[13]}]
set_property -dict { PACKAGE_PIN AA16 IOSTANDARD LVCMOS33 } [get_ports {HDMI_D[14]}]
set_property -dict { PACKAGE_PIN AB17 IOSTANDARD LVCMOS33 } [get_ports {HDMI_D[15]}]
set_property -dict { PACKAGE_PIN AA17 IOSTANDARD LVCMOS33 } [get_ports {HDMI_D[16]}]
set_property -dict { PACKAGE_PIN Y15  IOSTANDARD LVCMOS33 } [get_ports {HDMI_D[17]}]
set_property -dict { PACKAGE_PIN W13  IOSTANDARD LVCMOS33 } [get_ports {HDMI_D[18]}]
set_property -dict { PACKAGE_PIN W15  IOSTANDARD LVCMOS33 } [get_ports {HDMI_D[19]}]
set_property -dict { PACKAGE_PIN V15  IOSTANDARD LVCMOS33 } [get_ports {HDMI_D[20]}]
set_property -dict { PACKAGE_PIN U17  IOSTANDARD LVCMOS33 } [get_ports {HDMI_D[21]}]
set_property -dict { PACKAGE_PIN V14  IOSTANDARD LVCMOS33 } [get_ports {HDMI_D[22]}]
set_property -dict { PACKAGE_PIN V13  IOSTANDARD LVCMOS33 } [get_ports {HDMI_D[23]}]
set_property -dict { PACKAGE_PIN V17 IOSTANDARD LVCMOS33 } [get_ports HDMI_HSYNC]
set_property -dict { PACKAGE_PIN W17 IOSTANDARD LVCMOS33 } [get_ports HDMI_VSYNC]
set_property -dict { PACKAGE_PIN W18 IOSTANDARD LVCMOS33 } [get_ports HDMI_CLK]
set_property -dict { PACKAGE_PIN AA18 IOSTANDARD LVCMOS33 } [get_ports HDMI_SCL]
set_property -dict { PACKAGE_PIN Y16  IOSTANDARD LVCMOS33 } [get_ports HDMI_SDA]

## Asynchronous user inputs and the external I2C lines.
set_false_path -from [get_ports {BTNL BTNR BTNC BTNU SW0 HDMI_SDA HDMI_SCL}]
set_false_path -to [get_ports {LED[*] HDMI_SDA HDMI_SCL}]

## Forwarded clock and ADV7511 input setup/hold budget.
create_generated_clock -name hdmi_pixel_clk -source [get_ports CLK_100M] -multiply_by 81 -divide_by 322 [get_ports HDMI_CLK]
set video_outputs [get_ports {HDMI_D[*] HDMI_HSYNC HDMI_VSYNC}]
set_output_delay -clock hdmi_pixel_clk -max 3.0 $video_outputs
set_output_delay -clock hdmi_pixel_clk -min -2.5 $video_outputs
