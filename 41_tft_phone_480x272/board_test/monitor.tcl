# Read-only monitor. Accept two identical reads to discard a snapshot captured at VSYNC.
set cables [get_hardware_names]
if {[llength $cables]!=1} {error "Expected one USB-Blaster"}
set hw [lindex $cables 0]
set devices [get_device_names -hardware_name $hw]
if {[llength $devices]!=1 || ![regexp -nocase {020F10DD} $devices]} {error "Unexpected chain $devices"}
open_device -hardware_name $hw -device_name [lindex $devices 0]
device_lock -timeout 5000
device_virtual_ir_shift -instance_index 0 -ir_value 1 -no_captured_ir_value
proc snapshot {} {
    return [string toupper [device_virtual_dr_shift -instance_index 0 -length 128 -value_in_hex]]
}
set count 0
set end [expr {[clock milliseconds]+80500}]
for {set i 0} {[clock milliseconds]<$end} {incr i} {
    set s [snapshot]
    if {$s eq [snapshot] && [string range $s 0 1] eq "37"} {
        scan [string range $s 2 3] %x flags
        scan [string range $s 18 23] %x scans
        puts "TFT [clock milliseconds] app=[expr {$flags>>5}] page=[expr {$flags>>5==7 ? 0 : 1+(($flags>>4)&1)}] restored=[expr {$flags>>5==7 && (($flags>>4)&1)}] touch=[expr {($flags>>3)&1}] rtc=[expr {($flags>>2)&1}] date_ok=[expr {($flags>>1)&1}] full=[expr {$flags&1}] date=[string range $s 4 9] time=[string range $s 10 15] taps_hex=[string range $s 16 17] scan=$scans crc=[string range $s 24 31]"
        incr count
    }
    after 250
}
device_unlock
close_device
if {$count==0} {error "No matching scan probe"}
exit 0
