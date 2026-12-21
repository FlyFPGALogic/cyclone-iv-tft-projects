source [file join [file dirname [info script]] link.tcl]
connect
foreach packet {43504802 F17B0005 43504803 A57C0004} {
    puts "LAUNCH [clock milliseconds] $packet [transact $packet]"
    after 4900
    puts "RESULT [clock milliseconds] [transact status]"
    flush stdout
}
close_device
exit 0
