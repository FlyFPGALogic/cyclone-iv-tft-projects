# Read-only virtual JTAG view. Bytes are displayed in I2C wire order.
set cables [get_hardware_names]
if {[llength $cables]!=1} {error "Expected one USB-Blaster"}
set hw [lindex $cables 0]
set devs [get_device_names -hardware_name $hw]
if {[llength $devs]!=1 || ![regexp -nocase {020F10DD} $devs]} {error "Unexpected JTAG chain: $devs"}
open_device -hardware_name $hw -device_name [lindex $devs 0]
device_lock -timeout 5000
device_virtual_ir_shift -instance_index 0 -ir_value 3 -no_captured_ir_value
set limit [lindex $argv 0]
if {$limit eq ""} {set limit 6}
set old ""
for {set i 0} {$i<$limit} {incr i} {
    set s [string toupper [device_virtual_dr_shift -instance_index 0 -length 224 -value_in_hex]]
    if {[string range $s 0 1] ne "CA"} {error "Unexpected status $s"}
    if {$s ne $old || $i==($limit-1)} {
        puts "CTP [clock milliseconds] addr=[string range $s 2 3] failures=[string range $s 4 5] flags=[string range $s 6 7] id=[string range $s 8 23] cfg=[string range $s 24 39] point=[string range $s 40 55]"
        flush stdout
    }
    set old $s
    after 80
}
device_unlock
close_device
exit 0
