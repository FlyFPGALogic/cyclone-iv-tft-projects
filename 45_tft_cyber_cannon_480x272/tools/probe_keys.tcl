# Read live raw states of K11 (T_PAD1) and B14 (T_PAD2) from running EP4CE10 via Virtual JTAG
set cables [get_hardware_names]
if {[llength $cables] == 0} { error "No USB-Blaster found" }
set hw [lindex $cables 0]
set devs [get_device_names -hardware_name $hw]
set dev [lindex $devs 0]
open_device -hardware_name $hw -device_name $dev
device_lock -timeout 5000
device_virtual_ir_shift -instance_index 0 -ir_value 1 -no_captured_ir_value
set count [lindex $argv 0]
if {$count eq ""} { set count 10 }
for {set i 0} {$i < $count} {incr i} {
    set hex [string toupper [device_virtual_dr_shift -instance_index 0 -length 32 -value_in_hex]]
    set val [expr 0x$hex]
    set magic [expr ($val >> 24) & 0xFF]
    set el    [expr ($val >> 16) & 0xFF]
    set er    [expr ($val >> 8)  & 0xFF]
    set flg   [expr $val & 0xFF]
    set k11   [expr ($flg >> 7) & 1]
    set b14   [expr ($flg >> 6) & 1]
    set rl    [expr ($flg >> 5) & 1]
    set rr    [expr ($flg >> 4) & 1]
    set ml    [expr ($flg >> 3) & 1]
    set mr    [expr ($flg >> 2) & 1]
    puts [format "t=%d hex=%s K11=%d B14=%d rawL=%d rawR=%d movL=%d movR=%d edgesL=%d edgesR=%d" \
          [clock milliseconds] $hex $k11 $b14 $rl $rr $ml $mr $el $er]
    flush stdout
    after 150
}
device_unlock
close_device
exit 0
