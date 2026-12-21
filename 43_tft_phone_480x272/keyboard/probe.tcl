# One read per request. Never keep a device open while waiting for stdin.
source [file join [file dirname [info script]] link.tcl]
proc probe {} {
    set state offline
    if {![catch {connect}]} {
        if {![catch {device_lock -timeout 1}]} {
            catch {set state [readid]}
            catch {device_unlock}
        }
        if {[catch {close_device}]} {exit 2}
    } else {
        catch {close_device}
    }
    return $state
}
while {[gets stdin cmd]>=0 && $cmd eq "probe"} {
    puts stderr "PROBE [probe]"
    flush stderr
}
exit 0
