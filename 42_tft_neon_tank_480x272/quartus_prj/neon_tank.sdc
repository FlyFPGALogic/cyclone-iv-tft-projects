create_clock -name sys_clk -period 20.000 [get_ports {sys_clk}]
derive_pll_clocks
derive_clock_uncertainty
set_false_path -from [get_ports {key_n[*] ctp_sda sys_rst_n}]
set_clock_groups -asynchronous -group [get_clocks {altera_reserved_tck}]
