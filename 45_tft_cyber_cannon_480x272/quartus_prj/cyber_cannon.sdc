create_clock -name sys_clk -period 20.000 [get_ports {sys_clk}]
derive_pll_clocks
derive_clock_uncertainty
set_false_path -from [get_ports {sys_rst_n key_n[*] ctp_sda ctp_int}]
set_false_path -to [get_ports {rgb_tft[*] hsync vsync tft_clk tft_de tft_bl ctp_scl ctp_sda ctp_rst_n ctp_int}]
set_clock_groups -asynchronous -group [get_clocks {sys_clk}]
