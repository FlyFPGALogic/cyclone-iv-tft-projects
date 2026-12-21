# Read only. Sample the v3 scanout monitor once per ~65 ms.
set hw [get_hardware_names]
if {[llength $hw]!=1} {error "Need one connected USB-Blaster"}
set cable [lindex $hw 0]
set devs [get_device_names -hardware_name $cable]
if {[llength $devs]!=1} {error "Need a single FPGA"}
open_device -hardware_name $cable -device_name [lindex $devs 0]
device_lock -timeout 5000
device_virtual_ir_shift -instance_index 0 -ir_value 1 -no_captured_ir_value
set loop [info exists ::env(TFT_LOOP_TEST)]
set file [expr {$loop ? "loop_samples.txt" : "scanout.txt"}]
set out [open $file w]
set limit [expr {$loop ? 2350 : 150}]
for {set i 0} {$i<$limit} {incr i} {
    set x [device_virtual_dr_shift -instance_index 0 -length 128 -value_in_hex]
    puts $out "[clock milliseconds] $x"
    flush $out
    if {$loop} {
        scan [string range $x 16 19] %x frame
        if {$frame>=6800 && $i>=150} break
        after 100
    } else {after 60}
}
close $out
device_unlock
close_device
