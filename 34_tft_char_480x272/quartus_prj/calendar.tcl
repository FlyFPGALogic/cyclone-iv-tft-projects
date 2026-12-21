# quartus_stp -t calendar.tcl           (read only)
# quartus_stp -t calendar.tcl sync-date (use the PC calendar, keep board time)
proc ir {cmd} {
    device_virtual_ir_shift -instance_index 0 -ir_value $cmd -no_captured_ir_value
}
proc read_clock {} {
    ir 1
    set last ""
    for {set i 0} {$i<10} {incr i} {
        set raw [string toupper [device_virtual_dr_shift -instance_index 0 -length 64 -value_in_hex]]
        if {$raw eq $last && [regexp {^C7([A-F0-9]{2})([0-9]{6})([0-9]{6})$} $raw all flags date hms]} {
            scan $flags %x f
            puts "CLOCK date=20$date hms=$hms weekday=[expr {$f & 7}] RTC=[expr {$f >> 7}] valid_date=[expr {($f>>6)&1}] edit=[expr {($f>>3)&7}]"
            return [list $date $hms $f]
        }
        set last $raw
        after 10
    }
    error "No stable portrait clock status"
}
proc run {mode} {
    set cables [get_hardware_names]
    if {[llength $cables]!=1} {error "Expected one USB-Blaster"}
    set hw [lindex $cables 0]
    set devs [get_device_names -hardware_name $hw]
    if {[llength $devs]!=1 || ![regexp -nocase {020F10DD} $devs]} {error "Unexpected JTAG chain: $devs"}
    open_device -hardware_name $hw -device_name [lindex $devs 0]
    device_lock -timeout 5000
    set now [clock seconds]
    set today [clock format $now -format %y%m%d]
    set dow [clock format $now -format %w]
    puts "PC date=20$today weekday=$dow"
    lassign [read_clock] first hh flags
    if {$mode eq "sync-date"} {
        if {($flags & 0xB8)!=0x80} {error "Clock is not in RTC run mode"}
        if {$first ne $today || !($flags & 0x40)} {
            if {[string range $hh 0 3] eq "2359"} {error "Avoid a date change during midnight"}
            ir 2
            device_virtual_dr_shift -instance_index 0 -length 32 -dr_value "DA$today" -value_in_hex -no_captured_dr_value
            after 350
        }
    }
    lassign [read_clock] date1 t1 f1
    after 1300
    lassign [read_clock] date2 t2 f2
    if {$t1 eq $t2} {error "Clock is not advancing"}
    if {$mode eq "sync-date" || $mode eq "check"} {
        if {$date2 ne $today || ($f2 & 7)!=$dow || ($f2 & 0xF8)!=0xC0} {
            error "RTC calendar verification failed"
        }
        puts "PASS RTC date, weekday, running seconds"
    }
}
set result [catch {run [lindex $argv 0]} msg]
catch {device_unlock}
catch {close_device}
if {$result} {puts stderr $msg; exit 1}
exit 0
