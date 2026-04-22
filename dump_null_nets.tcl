# ============================================================
# dump_null_nets.tcl
# Finds and reports "null nets" in Fusion Compiler —
# nets that have no connected pins (no owner/driver/load).
#
# Categories reported:
#   1. Nets with ZERO connected pins (truly orphaned)
#   2. Nets with no driver pin  (undriven)
#   3. Nets with no load pin    (unloaded / floating output)
#
# Usage (fc_shell):
#   source dump_null_nets.tcl
#   dump_null_nets                      ;# default: all three checks
#   dump_null_nets -mode orphan         ;# only zero-pin nets
#   dump_null_nets -mode undriven       ;# only undriven nets
#   dump_null_nets -mode unloaded       ;# only unloaded nets
#   dump_null_nets -out /tmp/null.rpt   ;# save to file
# ============================================================

proc dump_null_nets { args } {

  # -------- defaults --------
  set MODE    "all"    ;# all | orphan | undriven | unloaded
  set OUT     ""

  # -------- parse args --------
  set i 0
  while {$i < [llength $args]} {
    set a [lindex $args $i]
    switch -- $a {
      -mode { incr i; set MODE [lindex $args $i] }
      -out  { incr i; set OUT  [lindex $args $i] }
      default { puts "WARNING: Unknown option '$a' — ignored" }
    }
    incr i
  }

  # -------- open output --------
  set fh ""
  if {$OUT ne ""} {
    set fh [open $OUT w]
  }

  proc _log {line} {
    upvar fh fh
    puts $line
    if {$fh ne ""} { puts $fh $line }
  }

  set ts [clock format [clock seconds] -format "%Y-%m-%d %H:%M:%S"]
  _log "# ============================================================"
  _log "# Null Net Report — Fusion Compiler"
  _log "# Design    : [get_attribute [current_design] full_name]"
  _log "# Generated : $ts"
  _log "# Mode      : $MODE"
  _log "# ============================================================"

  # -------- collect all nets --------
  _log ""
  _log "Collecting all hierarchical nets ..."
  set all_nets [get_nets -hierarchical *]
  set total    [sizeof_collection $all_nets]
  _log "Total nets : $total"
  _log ""

  # -------- counters --------
  set cnt_orphan   0
  set cnt_undriven 0
  set cnt_unloaded 0

  set orphan_list   {}
  set undriven_list {}
  set unloaded_list {}

  # -------- iterate --------
  foreach_in_collection net $all_nets {
    set nname [get_attribute $net full_name]

    # All pins on this net
    set all_pins    [get_pins -quiet -of_objects $net]
    set n_all_pins  [sizeof_collection $all_pins]

    # Category 1: zero pins total → truly orphaned net
    if {$n_all_pins == 0} {
      lappend orphan_list $nname
      incr cnt_orphan
      continue
    }

    # Category 2: no driver (output/inout pin)
    if {$MODE eq "all" || $MODE eq "undriven"} {
      set drivers [get_pins -quiet -of_objects $net -filter "direction==out || direction==inout"]
      # Also include design ports driving into the net
      set port_drivers [get_ports -quiet -of_objects $net -filter "direction==in || direction==inout"]
      set total_drivers [expr {[sizeof_collection $drivers] + [sizeof_collection $port_drivers]}]
      if {$total_drivers == 0} {
        lappend undriven_list $nname
        incr cnt_undriven
      }
    }

    # Category 3: no load (input/inout pin)
    if {$MODE eq "all" || $MODE eq "unloaded"} {
      set loads [get_pins -quiet -of_objects $net -filter "direction==in || direction==inout"]
      set port_loads [get_ports -quiet -of_objects $net -filter "direction==out || direction==inout"]
      set total_loads [expr {[sizeof_collection $loads] + [sizeof_collection $port_loads]}]
      if {$total_loads == 0} {
        lappend unloaded_list $nname
        incr cnt_unloaded
      }
    }
  }

  # -------- report: orphaned --------
  if {$MODE eq "all" || $MODE eq "orphan"} {
    _log "===== CATEGORY 1: Orphaned Nets (zero connected pins) ====="
    if {$cnt_orphan == 0} {
      _log "  None found."
    } else {
      foreach n $orphan_list { _log "  ORPHAN  $n" }
    }
    _log "  Count : $cnt_orphan"
    _log ""
  }

  # -------- report: undriven --------
  if {$MODE eq "all" || $MODE eq "undriven"} {
    _log "===== CATEGORY 2: Undriven Nets (no driver/output pin) ====="
    if {$cnt_undriven == 0} {
      _log "  None found."
    } else {
      foreach n $undriven_list { _log "  UNDRIVEN  $n" }
    }
    _log "  Count : $cnt_undriven"
    _log ""
  }

  # -------- report: unloaded --------
  if {$MODE eq "all" || $MODE eq "unloaded"} {
    _log "===== CATEGORY 3: Unloaded Nets (no sink/input pin) ====="
    if {$cnt_unloaded == 0} {
      _log "  None found."
    } else {
      foreach n $unloaded_list { _log "  UNLOADED  $n" }
    }
    _log "  Count : $cnt_unloaded"
    _log ""
  }

  # -------- summary --------
  set total_issues [expr {$cnt_orphan + $cnt_undriven + $cnt_unloaded}]
  _log "===== SUMMARY ====="
  _log "  Total nets checked  : $total"
  _log "  Orphaned (no pins)  : $cnt_orphan"
  _log "  Undriven            : $cnt_undriven"
  _log "  Unloaded            : $cnt_unloaded"
  _log "  Total issues        : $total_issues"
  if {$total_issues == 0} {
    _log "  ALL CLEAR — no null nets found."
  }
  _log ""

  if {$fh ne ""} {
    close $fh
    puts "Report written to: $OUT"
  }

  return $total_issues
}

# ── Auto-run when sourced ──
puts "Procedure 'dump_null_nets' loaded."
puts "Running full null-net check ..."
puts ""
dump_null_nets
