create_clock -name sys_clk -period 20.000 [get_ports {sys_clk}]
derive_pll_clocks
# Quartus supplies the JTAG clock automatically for sld_virtual_jtag.
set_clock_groups -asynchronous -group [get_clocks {altera_reserved_tck}]
derive_clock_uncertainty
