create_clock -name sys_clk -period 20.000 [get_ports sys_clk]
# Check the independent DVP domain up to 100 MHz. Confirm against the module.
create_clock -name ov5640_pclk -period 10.000 [get_ports ov5640_pclk]
derive_pll_clocks
# The original SCCB divider toggles every 25 cycles of the 9 MHz clock.
create_generated_clock -name sccb_div -source [get_pins {*|i2c_ctrl_inst|i2c_clk|clk}] -divide_by 50 [get_pins {*|i2c_ctrl_inst|i2c_clk|q}]
derive_clock_uncertainty
set_clock_groups -asynchronous -group [get_clocks ov5640_pclk]
