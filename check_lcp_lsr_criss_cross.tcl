# check_lcp_lsr_criss_cross.tcl
#
# Purpose:
#   Detect criss-cross routing errors between lcp_lsr rd-registers and
#   fd-registers by tracing the "o" (Q) output pin through combinational
#   logic and recording which lib_pin endpoint it reaches.
#
#   - Registers matching *lcp_lsr_rd*reg* : expected endpoint lib_pin_name == "rd"
#                                            VIOLATION if it reaches "fd" pin
#   - Registers matching *lcp_lsr_fd*reg* : expected endpoint lib_pin_name == "fd"
#                                            VIOLATION if it reaches "rd" pin
#
# Usage (after source):
#   check_lcp_lsr_criss_cross
#   check_lcp_lsr_criss_cross -out /tmp/criss.rpt
#   check_lcp_lsr_criss_cross -depth 100
#   check_lcp_lsr_criss_cross -rd_pat {*lcp_lsr_rd*reg*} -fd_pat {*lcp_lsr_fd*reg*}
# ------------------------------------------------------------------------------

# ------------------------------------------------------------------------------
# _clsr_forward_bfs  start_pin_name  max_depth
#
#   BFS forward from an output pin through combinational cells.
#   Stops propagating through sequential cells.
#   Returns list of {full_pin_name lib_pin_name} where lib_pin_name is "rd"|"fd".
# ------------------------------------------------------------------------------
proc _clsr_forward_bfs { start_pin_name max_depth } {
    array set _vis {}          ;# visited nets (by full_name)
    set result {}
    set queue [list $start_pin_name]

    for {set d 0} {$d < $max_depth && [llength $queue] > 0} {incr d} {
        set nq {}
        foreach pin_name $queue {
            set drv [get_pins -quiet $pin_name]
            if {[sizeof_collection $drv] == 0} continue

            set net [get_nets -quiet -of_objects $drv]
            if {[sizeof_collection $net] == 0} continue
            set nname [get_attribute $net full_name]
            if {[info exists _vis($nname)]} continue
            set _vis($nname) 1

            # Inspect every sink pin on this net
            foreach_in_collection sp [get_pins -quiet -of_objects $net \
                                          -filter {pin_direction==in}] {
                set lp [get_attribute -quiet $sp lib_pin_name]

                if {$lp eq "rd" || $lp eq "fd"} {
                    # Found a target endpoint
                    lappend result [list [get_attribute $sp full_name] $lp]
                } else {
                    # Propagate through this cell if it is combinational
                    set owner [get_cells -quiet -of_objects $sp]
                    if {[sizeof_collection $owner] == 0} continue

                    set is_seq [get_attribute -quiet $owner is_sequential]
                    if {[string equal -nocase $is_seq "true"] || \
                        $is_seq eq "1"} continue

                    foreach_in_collection op [get_pins -quiet \
                        -of_objects $owner -filter {pin_direction==out}] {
                        lappend nq [get_attribute $op full_name]
                    }
                }
            }
        }
        # Deduplicate before next BFS level
        set queue [lsort -unique $nq]
    }
    return $result
}

# ------------------------------------------------------------------------------
# check_lcp_lsr_criss_cross  [-out file]  [-depth N]
#                             [-rd_pat pattern]  [-fd_pat pattern]
# ------------------------------------------------------------------------------
proc check_lcp_lsr_criss_cross { args } {
    # ── Defaults ────────────────────────────────────────────────────────────
    set out_file  "lcp_lsr_criss_cross.rpt"
    set max_depth 50
    set rd_pat    {*lcp_lsr_rd*reg*}
    set fd_pat    {*lcp_lsr_fd*reg*}

    # ── Parse arguments ─────────────────────────────────────────────────────
    for {set i 0} {$i < [llength $args]} {incr i} {
        set a [lindex $args $i]
        switch -- $a {
            -out    { incr i; set out_file  [lindex $args $i] }
            -depth  { incr i; set max_depth [lindex $args $i] }
            -rd_pat { incr i; set rd_pat    [lindex $args $i] }
            -fd_pat { incr i; set fd_pat    [lindex $args $i] }
            default { puts "WARN: unknown argument '$a'" }
        }
    }

    # ── Open report file ────────────────────────────────────────────────────
    set fh [open $out_file w]
    set ts [clock format [clock seconds] -format "%Y-%m-%d %H:%M:%S"]
    puts $fh "# LCP LSR Criss-Cross Report"
    puts $fh "# Generated : $ts"
    puts $fh "# RD pattern: $rd_pat  (expected endpoint lib_pin_name: rd)"
    puts $fh "# FD pattern: $fd_pat  (expected endpoint lib_pin_name: fd)"
    puts $fh "# BFS depth : $max_depth"
    puts $fh "# [string repeat - 76]"
    puts $fh ""

    set total_violations 0

    # ── Section 1: RD registers ─────────────────────────────────────────────
    puts $fh "## RD Registers  ($rd_pat)  ->  expect lib_pin_name == rd"
    puts $fh ""

    set rd_cells [get_cells -quiet -hierarchical -filter "full_name=~$rd_pat"]
    set n_rd [sizeof_collection $rd_cells]
    puts "Checking $n_rd RD registers (pattern: $rd_pat) ..."

    set rd_violations 0
    foreach_in_collection cell $rd_cells {
        set cname [get_attribute $cell full_name]
        set o_pin [get_pins -quiet ${cname}/o]
        if {[sizeof_collection $o_pin] == 0} {
            puts $fh "  WARN  : $cname  -- 'o' pin not found"
            continue
        }

        set eps [_clsr_forward_bfs ${cname}/o $max_depth]
        foreach ep $eps {
            lassign $ep ep_pin ep_lp
            if {$ep_lp eq "fd"} {
                puts $fh "  CRISS-CROSS  RD-reg '$cname'"
                puts $fh "               -> reaches FD pin '$ep_pin'"
                incr rd_violations
                incr total_violations
            }
        }
    }
    if {$rd_violations == 0} { puts $fh "  (no violations)" }

    # ── Section 2: FD registers ─────────────────────────────────────────────
    puts $fh ""
    puts $fh "## FD Registers  ($fd_pat)  ->  expect lib_pin_name == fd"
    puts $fh ""

    set fd_cells [get_cells -quiet -hierarchical -filter "full_name=~$fd_pat"]
    set n_fd [sizeof_collection $fd_cells]
    puts "Checking $n_fd FD registers (pattern: $fd_pat) ..."

    set fd_violations 0
    foreach_in_collection cell $fd_cells {
        set cname [get_attribute $cell full_name]
        set o_pin [get_pins -quiet ${cname}/o]
        if {[sizeof_collection $o_pin] == 0} {
            puts $fh "  WARN  : $cname  -- 'o' pin not found"
            continue
        }

        set eps [_clsr_forward_bfs ${cname}/o $max_depth]
        foreach ep $eps {
            lassign $ep ep_pin ep_lp
            if {$ep_lp eq "rd"} {
                puts $fh "  CRISS-CROSS  FD-reg '$cname'"
                puts $fh "               -> reaches RD pin '$ep_pin'"
                incr fd_violations
                incr total_violations
            }
        }
    }
    if {$fd_violations == 0} { puts $fh "  (no violations)" }

    # ── Summary ─────────────────────────────────────────────────────────────
    puts $fh ""
    puts $fh "# [string repeat - 76]"
    puts $fh "# SUMMARY"
    puts $fh "#   RD registers checked : $n_rd"
    puts $fh "#   FD registers checked : $n_fd"
    puts $fh "#   RD-reg -> FD violations : $rd_violations"
    puts $fh "#   FD-reg -> RD violations : $fd_violations"
    puts $fh "#   TOTAL VIOLATIONS        : $total_violations"
    close $fh

    puts ""
    puts "Report : $out_file"
    puts "  RD registers : $n_rd    FD registers : $n_fd"
    puts "  RD->FD violations : $rd_violations"
    puts "  FD->RD violations : $fd_violations"
    puts "  TOTAL VIOLATIONS  : $total_violations"
    return $total_violations
}

puts "Loaded: check_lcp_lsr_criss_cross  _clsr_forward_bfs"
puts "Usage:"
puts "  check_lcp_lsr_criss_cross"
puts "  check_lcp_lsr_criss_cross -out /path/to/report.rpt"
puts "  check_lcp_lsr_criss_cross -depth 100"
puts "  check_lcp_lsr_criss_cross -rd_pat {*lcp_lsr_rd*reg*} -fd_pat {*lcp_lsr_fd*reg*}"
