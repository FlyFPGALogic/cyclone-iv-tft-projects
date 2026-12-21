source [file join [file dirname [info script]] link.tcl]
proc check {command expected ms} {
    set before [transact $command]
    after $ms
    set state [transact status]
    puts "TEST $command $before -> $state"
    if {$state ne $expected} {error "Expected $expected, read $state"}
}
connect
set rc [catch {
    check status 43504807 100
    check 43504801 43504800 200
    check 43504802 43B17D00 1050
    check F17B0001 43B17D01 75
    check F17B0002 43B17D02 65
    check F17B0004 43B17D01 70
    check F17B0003 43B17D00 70
    check F17B0005 43504807 1100
    check 43504801 43504800 100
    check 43504803 437A4B00 1100
    check A57C0020 437A4B01 100
    check A57C0019 437A4B01 160
    check A57C0040 437A4B02 100
    check A57C0000 437A4B02 70
    check A57C0020 437A4B01 100
    check A57C0080 437A4B00 100
    check A57C0004 43504807 1100
} msg]
catch {close_device}
if {$rc} {puts "FAIL $msg"; exit 1}
puts "PASS both games and return"
exit 0
