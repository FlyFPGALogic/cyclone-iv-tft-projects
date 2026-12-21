# Use the same instance and IR width in all three images. Lock only for one
# transaction, never across stdin waits or while another programmer is active.
proc connect {} {
    set cables [get_hardware_names]
    if {[llength $cables]!=1 || ![string match *Blaster* [lindex $cables 0]]} {error "Check USB-Blaster"}
    set hw [lindex $cables 0]
    set ds [get_device_names -hardware_name $hw]
    if {[llength $ds]!=1 || ![regexp -nocase {020F10DD} $ds]} {error "Unexpected target"}
    set ::cable $hw
    set ::target [lindex $ds 0]
    reopen
}
proc reopen {} {
    open_device -hardware_name $::cable -device_name $::target
}
proc ir {n} {
    device_virtual_ir_shift -instance_index 0 -ir_value $n -no_captured_ir_value
}
proc readid {} {
    ir 3
    return [string toupper [device_virtual_dr_shift -instance_index 0 -length 32 -value_in_hex]]
}
proc transfer {packet} {
    set state [readid]
    set id [string range $state 0 5]
    if {($id eq "43B17D" && [regexp {^F17B000[1-5]$} $packet]) ||
        ($id eq "437A4B" && [regexp {^A57C00[0-9A-F]{2}$} $packet]) ||
        ($id eq "435048" && [regexp {^4350480[1-3]$} $packet])} {
        ir 2
        device_virtual_dr_shift -instance_index 0 -length 32 -dr_value $packet -value_in_hex -no_captured_dr_value
        set state [readid]
    }
    return $state
}
proc transact {packet} {
    device_lock -timeout 500
    set rc [catch {transfer $packet} state]
    catch {device_unlock}
    if {$rc} {error $state}
    if {$state eq "00000000" || $state eq "FFFFFFFF"} {
        close_device
        after 300
        reopen
    }
    return $state
}
