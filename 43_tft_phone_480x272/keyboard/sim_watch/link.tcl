proc record {v} {set f [open events.log a];puts $f $v;close $f}
proc connect {} {record OPEN}
proc device_lock args {record LOCK}
proc device_unlock {} {record UNLOCK}
proc close_device {} {record CLOSE}
proc readid {} {set f [open state.txt r];set s [string trim [read $f]];close $f;record $s;return $s}
proc transact args {return [readid]}
