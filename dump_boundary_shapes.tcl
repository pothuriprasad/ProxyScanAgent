# ============================================================
# dump_boundary_shapes.tcl
# Reports all routing wire shapes and via shapes that fall
# within MARGIN microns of the design boundary.
#
# Handles RECTILINEAR boundaries (L-shape, U-shape, notched, etc.)
# by iterating every edge segment of the boundary polygon and
# building a thin inward strip for each one.
# Duplicate shapes at corners are reported only once.
#
# Usage (fc_shell):
#   source dump_boundary_shapes.tcl
#   dump_boundary_shapes                       ;# default 0.2 um margin
#   dump_boundary_shapes -margin 0.5           ;# custom margin
#   dump_boundary_shapes -out /tmp/bnd_shp.rpt ;# save to file
#   dump_boundary_shapes -margin 0.2 -out /tmp/bnd_shp.rpt
# ============================================================

proc dump_boundary_shapes { args } {
  change_selection
  # -------- defaults --------
  set MARGIN  0.25
  set OUT     ""

  # -------- parse args --------
  set i 0
  while {$i < [llength $args]} {
    set a [lindex $args $i]
    switch -- $a {
      -margin { incr i; set MARGIN [lindex $args $i] }
      -out    { incr i; set OUT    [lindex $args $i] }
      default { puts "WARNING: Unknown option '$a' — ignored" }
    }
    incr i
  }

  # -------- output handle --------
  set fh ""
  if {$OUT ne ""} { set fh [open $OUT w] }

  proc _log {msg} {
    upvar fh fh
    puts $msg
    if {$fh ne ""} { puts $fh $msg }
  }

  # ------------------------------------------------------------------
  # 1. Get the boundary polygon (rectilinear or rectangular)
  #    FC returns a list of {x y} vertex pairs.
  # ------------------------------------------------------------------
  set boundary ""
  catch { set boundary [get_attribute [current_design] boundary] }

  # Flatten if nested: {{x1 y1} {x2 y2} ...}
  # Some FC versions return as a flat list; normalise to {{x y} ...}
  if {[llength $boundary] > 0 && [llength [lindex $boundary 0]] == 1} {
    # flat list: x1 y1 x2 y2 ...
    set pts {}
    for {set k 0} {$k < [llength $boundary]} {incr k 2} {
      lappend pts [list [lindex $boundary $k] [lindex $boundary [expr {$k+1}]]]
    }
    set boundary $pts
  }

  # Fallback: build rectangle from core_area
  if {[llength $boundary] == 0} {
    set core [get_attribute [current_design] core_area]
    set bllx [lindex [lindex $core 0] 0]; set blly [lindex [lindex $core 0] 1]
    set burx [lindex [lindex $core 1] 0]; set bury [lindex [lindex $core 1] 1]
    set boundary [list [list $bllx $blly] [list $burx $blly] \
                       [list $burx $bury] [list $bllx $bury]]
    _log "INFO: boundary attribute empty — using core_area rectangle."
  }

  set npts [llength $boundary]

  # ------------------------------------------------------------------
  # 2. Compute polygon centroid (used to determine inward direction
  #    for each edge — works for any rectilinear non-convex polygon
  #    as long as centroid is inside, which is typical for chip shapes)
  # ------------------------------------------------------------------
  set sum_x 0.0; set sum_y 0.0
  foreach pt $boundary {
    set sum_x [expr {$sum_x + [lindex $pt 0]}]
    set sum_y [expr {$sum_y + [lindex $pt 1]}]
  }
  set cx [expr {$sum_x / $npts}]
  set cy [expr {$sum_y / $npts}]

  set ts [clock format [clock seconds] -format "%Y-%m-%d %H:%M:%S"]
  _log "# ============================================================"
  _log "# Boundary Shape Proximity Report"
  _log "# Design     : [get_attribute [current_design] full_name]"
  _log "# Generated  : $ts"
  _log "# Margin     : ${MARGIN} um"
  _log "# Boundary   : $npts vertices (rectilinear-aware)"
  _log "# Centroid   : ($cx , $cy)"
  _log "# ============================================================"
  _log ""

  set E 0.001  ;# epsilon to catch shapes sitting exactly on the boundary

  # ------------------------------------------------------------------
  # 3. Seen-shape deduplication set (keyed on layer+bbox string)
  # ------------------------------------------------------------------
  array set seen_shapes {}
  set grand_wire  0
  set grand_via   0

  # ------------------------------------------------------------------
  # 4. Iterate every edge of the boundary polygon
  # ------------------------------------------------------------------
  for {set i 0} {$i < $npts} {incr i} {
    set p1 [lindex $boundary $i]
    set p2 [lindex $boundary [expr {($i + 1) % $npts}]]

    set x1 [lindex $p1 0];  set y1 [lindex $p1 1]
    set x2 [lindex $p2 0];  set y2 [lindex $p2 1]

    # Skip degenerate zero-length edges
    if {$x1 == $x2 && $y1 == $y2} continue

    # ---- Build inward strip rectangle for this edge ----
    if {$y1 == $y2} {
      # ---- Horizontal edge ----
      set sllx [expr {min($x1,$x2) - $E}]
      set surx [expr {max($x1,$x2) + $E}]
      if {$cy > $y1} {
        # interior is above → strip goes upward (inward)
        set slly [expr {$y1 - $E}]
        set sury [expr {$y1 + $MARGIN}]
        set dir  "inward=UP"
      } else {
        # interior is below → strip goes downward (inward)
        set slly [expr {$y1 - $MARGIN}]
        set sury [expr {$y1 + $E}]
        set dir  "inward=DOWN"
      }
      set edge_label "H-edge y=[format %.4f $y1]  x=[format %.4f $x1]→[format %.4f $x2]  ($dir)"
    } else {
      # ---- Vertical edge ----
      set slly [expr {min($y1,$y2) - $E}]
      set sury [expr {max($y1,$y2) + $E}]
      if {$cx > $x1} {
        # interior is to the right → strip goes rightward (inward)
        set sllx [expr {$x1 - $E}]
        set surx [expr {$x1 + $MARGIN}]
        set dir  "inward=RIGHT"
      } else {
        # interior is to the left → strip goes leftward (inward)
        set sllx [expr {$x1 - $MARGIN}]
        set surx [expr {$x1 + $E}]
        set dir  "inward=LEFT"
      }
      set edge_label "V-edge x=[format %.4f $x1]  y=[format %.4f $y1]→[format %.4f $y2]  ($dir)"
    }

    set strip [list [list $sllx $slly] [list $surx $sury]]
    _log "  ----- $edge_label -----"
    _log "        strip: {[format %.4f $sllx] [format %.4f $slly]} — {[format %.4f $surx] [format %.4f $sury]}"

    # ---- query wire shapes ----
    #set wire_shapes [get_shapes -quiet -within $strip  -filter "shape_use == drawing"]
    #set wire_shapes [get_shapes -quiet -within $strip -touching $strip -intersect $strip  -filter "shape_use == drawing"]
    set wire_shapes1 [get_shapes -quiet -within $strip  -filter "shape_use == detail_route||shape_use == user_route"]
    #set wire_shapes2 [get_shapes -quiet -touching $strip  -filter "shape_use == detail_route||shape_use == user_route"]
    #set wire_shapes3 [get_shapes -quiet -intersect $strip  -filter "shape_use == detail_route||shape_use == user_route"]
    append_to_collection wire_shapes $wire_shapes1
    #append_to_collection wire_shapes $wire_shapes2
    #append_to_collection wire_shapes $wire_shapes3

    set edge_wire 0
    foreach_in_collection sh $wire_shapes {
      change_selection -add $sh
      set layer [get_attribute $sh layer_name]
      set bbox  [get_attribute $sh bbox]
      set key   "WIRE:${layer}:${bbox}"
      if {[info exists seen_shapes($key)]} continue
      set seen_shapes($key) 1
      set bllx [lindex [lindex $bbox 0] 0]; set blly [lindex [lindex $bbox 0] 1]
      set burx [lindex [lindex $bbox 1] 0]; set bury [lindex [lindex $bbox 1] 1]
      set owner ""
      catch { set owner [get_attribute [get_nets -quiet -of_objects $sh] full_name] }
      _log "    WIRE  layer=$layer  bbox={$bllx $blly $burx $bury}  net=$owner"
      incr edge_wire
      incr grand_wire
    }
    if {$edge_wire == 0} { _log "    (no wire shapes)" }

    # ---- query via/cut shapes ----
    set via_shapes [get_shapes -quiet -within $strip \
                     -filter "shape_use == cut || shape_use == via"]
    set edge_via 0
    # Fallback to get_vias if shape query returned 0
    if {[sizeof_collection $via_shapes] == 0} {
      catch { set via_shapes [get_vias -quiet -within $strip] }
    }
    foreach_in_collection vsh $via_shapes {
      change_selection -add $vsh
      set bbox  [get_attribute $vsh bbox]
      set lname ""
      catch { set lname [get_attribute $vsh layer_name] }
      if {$lname eq ""} { catch { set lname [get_attribute $vsh via_def_name] } }
      set key "VIA:${lname}:${bbox}"
      if {[info exists seen_shapes($key)]} continue
      set seen_shapes($key) 1
      set bllx [lindex [lindex $bbox 0] 0]; set blly [lindex [lindex $bbox 0] 1]
      set burx [lindex [lindex $bbox 1] 0]; set bury [lindex [lindex $bbox 1] 1]
      set owner ""
      catch { set owner [get_attribute [get_nets -quiet -of_objects $vsh] full_name] }
      _log "    VIA   layer/def=$lname  bbox={$bllx $blly $burx $bury}  net=$owner"
      incr edge_via
      incr grand_via
    }
    if {$edge_via == 0} { _log "    (no via shapes)" }

    _log "        edge subtotal: wires=$edge_wire  vias=$edge_via"
    _log ""
  }

  # ------------------------------------------------------------------
  # 5. Summary
  # ------------------------------------------------------------------
  set grand_total [expr {$grand_wire + $grand_via}]
  _log "===== SUMMARY ====="
  _log "  Boundary vertices  : $npts (rectilinear polygon)"
  _log "  Margin checked     : ${MARGIN} um"
  _log "  Wire shapes found  : $grand_wire"
  _log "  Via  shapes found  : $grand_via"
  _log "  Total (dedup)      : $grand_total"
  if {$grand_total == 0} {
    _log "  ALL CLEAR — no routing/via shapes within ${MARGIN} um of boundary."
  } else {
    _log "  Review shapes above — they may cause DRC/antenna issues at tape-out."
  }
  _log ""

  if {$fh ne ""} {
    close $fh
    puts "Report written to: $OUT"
  }

  return $grand_total
}

# ── Auto-run when sourced ──
puts "Procedure 'dump_boundary_shapes' loaded."
puts "Running with default margin = 0.2 um ..."
puts ""
dump_boundary_shapes
