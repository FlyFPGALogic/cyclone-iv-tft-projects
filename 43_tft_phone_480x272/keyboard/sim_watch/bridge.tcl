source [file join [file dirname [info script]] link.tcl]
set live 0
while {[gets stdin packet]>=0} {
    if {$packet eq "quit"} break
    if {[catch {
        if {!$live} {connect; set live 1}
        set state [transact [string trim $packet]]
    } why]} {
        catch {close_device}
        set live 0
        set state offline
    }
    # Reconfiguration can briefly invalidate the cached virtual hub.
    if {$state eq "offline" && [info exists ::target]} {
        after 300
        if {![catch {reopen; set live 1; set state [transact status]}]} {
            set live 1
        } else {catch {close_device}; set live 0}
    }
    if {$live && ![regexp {^(43B17D|437A4B)[0-9A-F]{2}$} $state]} {
        if {[catch {close_device}]} {exit 2}
        set live 0
    }
    if {[file exists monitor.flag] && (![info exists prev] || $state ne $prev)} {
        set log [open monitor.log a]
        puts $log "[clock milliseconds] $state"
        close $log
    }
    set prev $state
    puts stderr "PHONE $state"
    flush stderr
}
catch {close_device}
exit 0

