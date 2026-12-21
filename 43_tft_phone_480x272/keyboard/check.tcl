source [file join [file dirname [info script]] link.tcl]
connect
puts "STATUS [transact status]"
after 300
puts "STATUS [transact status]"
close_device
exit 0
