create_clock -name sys_clk -period 20.000 [get_ports {sys_clk}]
derive_pll_clocks
derive_clock_uncertainty
# Only asynchronous controls and dual-clock memory cross these domains.
set_clock_groups -asynchronous -group [get_clocks sys_clk] -group [get_clocks {*|altpll_component|auto_generated|pll1|clk[0]}]
set_false_path -from [get_ports {sys_rst_n rtc_sda ctp_sda key_n[*]}]
