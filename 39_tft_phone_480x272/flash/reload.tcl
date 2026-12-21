set cables [get_hardware_names]
if {[llength $cables]!=1} {error "Expected one USB-Blaster"}
set hw [lindex $cables 0]
set devices [get_device_names -hardware_name $hw]
if {[llength $devices]!=1 || ![regexp -nocase {020F10DD} $devices]} {error "Unexpected chain $devices"}
open_device -hardware_name $hw -device_name [lindex $devices 0]
device_lock -timeout 5000
# Trigger FPGA reconfiguration from its boot source, without sending a SOF.
device_ir_shift -ir_value 1 -no_captured_ir_value
after 10
device_ir_shift -ir_value 1023 -no_captured_ir_value
device_unlock
close_device
after 1500
exit 0
