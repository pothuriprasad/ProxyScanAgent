# ============================================================
# downsize_routing_blockages.tcl
# Shrinks every routing blockage in the design by SHRINK_BY
# microns on each side (all four edges pulled inward).
#
# Usage (fc_shell):
#   source downsize_routing_blockages.tcl
#   downsize_routing_blockages              ;# default shrink = 0.05 um
#   downsize_routing_blockages -shrink 0.1  ;# custom shrink value
#   downsize_routing_blockages -dry_run     ;# report only, no edits
#   downsize_routing_blockages -out /tmp/rb_resize.rpt
# ============================================================

proc downsize_routing_blockages { args } {

  # -------- defaults --------
  set SHRINK  0.005
  set DRY_RUN 0
  set OUT_FILE ""

  # -------- parse args --------
  set i 0
  while {$i < [llength $args]} {
    set a [lindex $args $i]
    switch -- $a {
      -shrink  { incr i; set SHRINK  [lindex $args $i] }
      -dry_run { set DRY_RUN 1 }
      -out     { incr i; set OUT_FILE [lindex $args $i] }
      default  { puts "WARNING: Unknown option '$a' — ignored" }
    }
    incr i
  }

  # -------- open report file if requested --------
  set fh ""
  if {$OUT_FILE ne ""} {
    set fh [open $OUT_FILE w]
    puts $fh "# Routing Blockage Downsize Report"
    puts $fh "# Generated : [clock format [clock seconds]]"
    puts $fh "# Shrink    : ${SHRINK} um per edge"
    puts $fh "# Dry-run   : $DRY_RUN"
    puts $fh "# [string repeat = 60]"
  }

  proc _log {fh msg} {
    puts $msg
    if {$fh ne ""} { puts $fh $msg }
  }

  # -------- collect all routing blockages --------
  set all_rb [get_routing_blockages -filter "is_td==true"]
  set total  [sizeof_collection $all_rb]

  _log $fh ""
  _log $fh "===== Routing Blockage Downsize  (shrink=${SHRINK} um/edge) ====="
  _log $fh "Total routing blockages found : $total"

  if {$total == 0} {
    _log $fh "Nothing to do."
    if {$fh ne ""} { close $fh }
    return 0
  }

  # -------- counters --------
  set n_resized   0
  set n_skipped   0
  set n_removed   0

  set_snap_setting -enabled {false}

  # -------- process each blockage --------
  foreach_in_collection rb $all_rb {

    # Get current bounding box
    set bbox [get_attribute $rb bbox]
    # bbox format: {{llx lly} {urx ury}}
    set llx [lindex [lindex $bbox 0] 0]
    set lly [lindex [lindex $bbox 0] 1]
    set urx [lindex [lindex $bbox 1] 0]
    set ury [lindex [lindex $bbox 1] 1]

    set name   [get_attribute $rb name]
    set layers [get_attribute $rb layers]

    # Compute new coordinates (shrink inward on all four sides)
    set new_llx [expr {$llx + $SHRINK}]
    set new_lly [expr {$lly + $SHRINK}]
    set new_urx [expr {$urx - $SHRINK}]
    set new_ury [expr {$ury - $SHRINK}]

    set new_w [expr {$new_urx - $new_llx}]
    set new_h [expr {$new_ury - $new_lly}]

    # Skip if resulting blockage would be zero or negative size
    if {$new_w <= 0 || $new_h <= 0} {
      _log $fh "  SKIP/REMOVE  '$name'  bbox={$llx $lly $urx $ury}  → result too small (${new_w}x${new_h})"
      if {!$DRY_RUN} {
        remove_routing_blockage $rb
        incr n_removed
      } else {
        incr n_skipped
      }
      continue
    }

    _log $fh "  RESIZE  '$name'  {$llx $lly $urx $ury}  →  {$new_llx $new_lly $new_urx $new_ury}"

    if {!$DRY_RUN} {
      # FC has no in-place bbox edit — must remove and recreate
      set rb_layers [get_attribute $rb layers]
      set rb_type   [get_attribute $rb is_td]
#     set rb_except [get_attribute $rb except_pg_nets]
      resize_objects [get_routing_blockages $rb] -bbox [list [list $new_llx $new_lly] [list $new_urx $new_ury]]
      #remove_routing_blockage $rb

#      set create_cmd [list create_routing_blockage \
#        -layers $rb_layers \
#        -bbox   [list [list $new_llx $new_lly] [list $new_urx $new_ury]]]
#      if {$rb_except} { lappend create_cmd -except_pg_nets }
#      eval $create_cmd

      incr n_resized
    } else {
      incr n_resized
    }
  }

  # -------- summary --------
  _log $fh ""
  _log $fh "===== SUMMARY ====="
  _log $fh "  Total blockages   : $total"
  if {$DRY_RUN} {
    _log $fh "  Would resize      : $n_resized"
    _log $fh "  Would remove      : $n_skipped  (became zero-size)"
    _log $fh "  DRY RUN — no changes applied."
  } else {
    _log $fh "  Resized           : $n_resized"
    _log $fh "  Removed (too small): $n_removed"
  }
  _log $fh ""

  if {$fh ne ""} {
    close $fh
    puts "Report written to: $OUT_FILE"
  }

  return $n_resized
}

  set_snap_setting -enabled {true}


# ── Auto-run with default 0.05 um shrink when sourced ──
puts "Procedure 'downsize_routing_blockages' loaded."
puts "Running with default shrink = 0.05 um ..."
puts ""
downsize_routing_blockages -shrink 0.05
