# Persistent stdin bridge. The Windows client sends a two-digit hexadecimal key mask.
proc ir {value} {
    device_virtual_ir_shift -instance_index 0 -ir_value $value -no_captured_ir_value
}
proc snapshot {} {
    ir 1
    set last ""
    for {set i 0} {$i<16} {incr i} {
        set raw [string toupper [device_virtual_dr_shift -instance_index 0 -length 32 -value_in_hex]]
        if {$raw eq $last && [regexp {^A5[0-9A-F]{6}$} $raw]} {
            scan [string range $raw 2 end] %x v
            return [expr {$v&7}]
        }
        set last $raw
    }
    error "Game not detected. Load the new neon_tank.sof first."
}
proc sendkey {key} {
    ir 2
    device_virtual_dr_shift -instance_index 0 -length 32 -dr_value "A57C00$key" -value_in_hex -no_captured_dr_value
}
proc bridge {} {
    set cables [get_hardware_names]
    if {[llength $cables]!=1} {error "Connect exactly one USB-Blaster"}
    set hw [lindex $cables 0]
    set devs [get_device_names -hardware_name $hw]
    if {[llength $devs]!=1 || ![regexp -nocase {020F10DD} $devs]} {error "Unexpected JTAG chain: $devs"}
    open_device -hardware_name $hw -device_name [lindex $devs 0]
    device_lock -timeout 3000
    puts stderr "TANK_READY [snapshot]"
    flush stderr
    while {[gets stdin key]>=0} {
        set key [string trim $key]
        if {$key eq "quit"} break
        if {[regexp {^[0-9A-F]{2}$} $key]} {
            sendkey $key
            # A captured read flushes Quartus queued writes before waiting for input.
            snapshot
        } elseif {$key eq "status"} {
            puts stderr "TANK_STATE [snapshot]"
            flush stderr
        }
    }
}
set result [catch {bridge} msg]
catch {device_unlock}
catch {close_device}
if {$result} {puts stderr "TANK_ERROR $msg"; exit 1}
exit 0



