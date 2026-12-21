# Persistent stdin bridge. The Windows client sends only four game commands.
proc ir {value} {
    device_virtual_ir_shift -instance_index 0 -ir_value $value -no_captured_ir_value
}
proc snapshot {} {
    ir 1
    set last ""
    for {set i 0} {$i<16} {incr i} {
        set raw [string toupper [device_virtual_dr_shift -instance_index 0 -length 32 -value_in_hex]]
        if {$raw eq $last && [regexp {^FB[0-9A-F]{6}$} $raw]} {
            scan [string range $raw 2 end] %x v
            return [list [expr {$v>>22}] [expr {($v>>13)&511}] [expr {($v>>3)&1023}] [expr {$v&7}]]
        }
        set last $raw
    }
    error "Game not detected. Load the new flying_bird.sof first."
}
proc sendkey {key} {
    ir 2
    device_virtual_dr_shift -instance_index 0 -length 32 -dr_value "F17B000$key" -value_in_hex -no_captured_dr_value
}
proc bridge {} {
    set cables [get_hardware_names]
    if {[llength $cables]!=1} {error "Connect exactly one USB-Blaster"}
    set hw [lindex $cables 0]
    set devs [get_device_names -hardware_name $hw]
    if {[llength $devs]!=1 || ![regexp -nocase {020F10DD} $devs]} {error "Unexpected JTAG chain: $devs"}
    open_device -hardware_name $hw -device_name [lindex $devs 0]
    device_lock -timeout 3000
    puts stderr "BIRD_READY [snapshot]"
    flush stderr
    while {[gets stdin key]>=0} {
        set key [string trim $key]
        if {$key eq "quit"} break
        if {[regexp {^[1-4]$} $key]} {
            sendkey $key
            # A captured read flushes Quartus queued writes before waiting for input.
            snapshot
        } elseif {$key eq "status"} {
            puts stderr "BIRD_STATE [snapshot]"
            flush stderr
        }
    }
}
set result [catch {bridge} msg]
catch {device_unlock}
catch {close_device}
if {$result} {puts stderr "BIRD_ERROR $msg"; exit 1}
exit 0


