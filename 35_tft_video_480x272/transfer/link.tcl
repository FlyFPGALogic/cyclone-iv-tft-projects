# Connect only to the local one-shot controller in card.py.
set io [socket 127.0.0.1 $::env(TFT_PORT)]
fconfigure $io -translation lf -buffering line
puts $io $::env(TFT_TOKEN)
proc ir {value} {
    device_virtual_ir_shift -instance_index 0 -ir_value $value -no_captured_ir_value
}
proc write_d {value} {
    device_virtual_dr_shift -instance_index 0 -length [expr {4*[string length $value]}] -dr_value $value -value_in_hex -no_captured_dr_value
}
proc read_d {bits} {
    return [device_virtual_dr_shift -instance_index 0 -length $bits -value_in_hex]
}
proc run {} {
    global io
    set cables [get_hardware_names]
    if {[llength $cables]!=1} {error "Need one USB-Blaster"}
    set hw [lindex $cables 0]
    set chips [get_device_names -hardware_name $hw]
    if {[llength $chips]!=1} {error "Need one device"}
    set dev [lindex $chips 0]
    puts "Cable $hw device $dev"
    open_device -hardware_name $hw -device_name $dev
    device_lock -timeout 8000
    ir 1
    puts $io "OK [read_d 96]"
    while {[gets $io line]>=0} {
        if {$line eq "quit"} break
        lassign $line command payload bytes
        if {$command eq "status"} {
            ir 1
            puts $io "OK [read_d 96]"
        } else {
            if {$payload ne "-"} { ir 3; write_d $payload }
            ir 2
            write_d $command
            ir 1
            set seq [string range $command 6 7]
            set timeout [expr {[clock milliseconds]+10000}]
            while {1} {
                set s [string tolower [read_d 96]]
                if {[string range $s 10 11] eq "e1"} {error "SD transport failure $s"}
                if {[string range $s 8 9] eq $seq && [string range $s 10 11] ne "02"} break
                if {[clock milliseconds]>$timeout} {error "Command timed out $s"}
            }
            set result ""
            if {$bytes>0} { ir 4; set result [read_d [expr {8*$bytes}]] }
            puts $io "OK $s $result"
        }
        flush $io
    }
    device_unlock
    close_device
}
if {[catch {run} msg]} {
    puts $io "FAIL $msg"
    flush $io
    catch {device_unlock}
    catch {close_device}
    exit 1
}
