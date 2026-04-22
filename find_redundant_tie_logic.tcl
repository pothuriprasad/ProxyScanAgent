# ============================================================
# find_redundant_tie_logic.tcl
#
# Traces all combinational logic fed by tie-high / tie-low
# cells.  Performs a forward BFS through combinational and
# sequential cells to determine whether any path ever reaches
# a primary port (design I/O).
#
# Decision per seed cell:
#   output reaches a PORT (directly or through flops) -> LIVE
#   output never reaches any port                     -> REDUNDANT
#
# Usage (fc_shell):
#   source find_redundant_tie_logic.tcl
#   find_redundant_tie_logic                      ;# report only (default)
#   find_redundant_tie_logic -remove              ;# report + delete cells
#   find_redundant_tie_logic -depth 30            ;# custom flop-stage limit
#   find_redundant_tie_logic -out /tmp/red.rpt    ;# save to file
#   find_redundant_tie_logic -remove -out /tmp/red.rpt
# ============================================================

# ------------------------------------------------------------------
# Global result cache - persists across calls within the session
#   ::_frtl_cache(<cell_full_name>)  ->  "port" | "noport"
# ------------------------------------------------------------------
if { ![info exists ::_frtl_cache] } {
  array set ::_frtl_cache {}
}
# ::_frtl_cone(<seed_name>) -> list of all cell names in its fanout cone
if { ![info exists ::_frtl_cone] } {
  array set ::_frtl_cone {}
}
# Global log file handle (set by find_redundant_tie_logic)
set ::_frtl_fh ""

# ------------------------------------------------------------------
# _frtl_bool  -  safely evaluate a boolean FC attribute
#   get_attribute can return "true", "false", "1", "0", or ""
# ------------------------------------------------------------------
proc _frtl_bool { cell attr } {
  catch { set v [get_attribute -quiet $cell $attr] } v
  if { $v eq "true" || $v eq "TRUE" || $v eq "1" } { return 1 }
  return 0
}

# ------------------------------------------------------------------
# _frtl_log  -  print to stdout and optionally to file
# ------------------------------------------------------------------
proc _frtl_log { msg } {
  puts $msg
  if { $::_frtl_fh ne "" } { puts $::_frtl_fh $msg }
}

# ------------------------------------------------------------------
# _frtl_enqueue_fanout  -  add direct cell fanout of a net to seeds array
# ------------------------------------------------------------------
proc _frtl_enqueue_fanout { net seeds_var } {
  upvar 1 $seeds_var seeds
  set sinks [get_pins -quiet -of_objects $net -filter "direction==in"]
  foreach_in_collection sp $sinks {
    set sc [get_cells -quiet -of_objects $sp]
    if { [sizeof_collection $sc] == 0 } continue
    set is_comb [_frtl_bool $sc is_combinational]
    set is_seq  [_frtl_bool $sc is_sequential]
    set is_icg  [_frtl_bool $sc is_integrated_clock_gating_cell]
    set is_phys [_frtl_bool $sc is_physical_only]
    set sname   [get_attribute $sc full_name]
    if { [string match "*/fs_*" $sname] || [string match "fs_*" $sname] } {
      # fs_* cell -- treat as live boundary, do not seed
      set ::_frtl_cache($sname) "port"
    } elseif { !$is_seq && !$is_icg && !$is_comb && !$is_phys && $sname ne "" } {
      # Macro driven directly by tie -- mark live immediately
      set ::_frtl_cache($sname) "port"
    } elseif { $is_comb || $is_seq } {
      if { ![info exists seeds($sname)] } {
        set seeds($sname) 1
      }
    }
  }
}

# ------------------------------------------------------------------
# _frtl_reaches_port  -  forward BFS from a single start cell
#   Returns 1 if any primary port is reachable, 0 otherwise.
# ------------------------------------------------------------------
proc _frtl_reaches_port { start_name max_depth } {

  # fast path - already known
  if { [info exists ::_frtl_cache($start_name)] } {
    if { $::_frtl_cache($start_name) eq "port" } { return 1 }
    return 0
  }

  # BFS queue entries: {cell_name depth}
  set queue       [list [list $start_name 0]]
  array set vis   { }
  set vis($start_name) 1
  set all_visited [list $start_name]
  set found_port  0

  while { [llength $queue] > 0 && !$found_port } {
    set entry     [lindex $queue 0]
    set queue     [lrange $queue 1 end]
    set cur_name  [lindex $entry 0]
    set depth     [lindex $entry 1]

    set cur_cell [get_cells -quiet $cur_name]
    if { [sizeof_collection $cur_cell] == 0 } continue

    set out_pins [get_pins -quiet -of_objects $cur_cell -filter "direction==out"]

    foreach_in_collection opin $out_pins {
      if { $found_port } break
      set net [get_nets -quiet -of_objects $opin]
      if { [sizeof_collection $net] == 0 } continue

      # primary port check
      set ports [get_ports -quiet -of_objects $net]
      if { [sizeof_collection $ports] > 0 } {
        set found_port 1
        break
      }

      set sinks [get_pins -quiet -of_objects $net -filter "direction==in"]
      foreach_in_collection spin $sinks {
        if { $found_port } break
        set nc [get_cells -quiet -of_objects $spin]
        if { [sizeof_collection $nc] == 0 } continue
        set nc_name [get_attribute $nc full_name]

        if { [info exists vis($nc_name)] } continue

        # cache hit from previous run
        if { [info exists ::_frtl_cache($nc_name)] } {
          if { $::_frtl_cache($nc_name) eq "port" } {
            set found_port 1
          }
          continue
        }

        set vis($nc_name) 1
        lappend all_visited $nc_name

        set is_seq  [_frtl_bool $nc is_sequential]
        set is_icg  [_frtl_bool $nc is_integrated_clock_gating_cell]
        set is_comb [_frtl_bool $nc is_combinational]
        set is_phys [_frtl_bool $nc is_physical_only]

        if { [string match "*/fs_*" $nc_name] || [string match "fs_*" $nc_name] } {
          # fs_* cell -- treat as live boundary (stops BFS)
          set found_port 1
          break
        } elseif { !$is_seq && !$is_icg && !$is_comb && !$is_phys } {
          # Macro cell -- treat as live boundary (stops BFS)
          set found_port 1
          break
        } elseif { $is_seq && !$is_icg } {
          if { $depth < $max_depth } {
            lappend queue [list $nc_name [expr {$depth + 1}]]
          }
        } elseif { $is_icg || $is_comb } {
          lappend queue [list $nc_name $depth]
        }
      }
    }
  }

  # bulk-update global cache
  foreach cname $all_visited {
    if { $found_port } {
      set ::_frtl_cache($cname) "port"
    } elseif { ![info exists ::_frtl_cache($cname)] } {
      set ::_frtl_cache($cname) "noport"
    }
  }
  # store full cone for reporting (only kept for redundant seeds)
  if { !$found_port } { set ::_frtl_cone($start_name) $all_visited }

  return $found_port
}


# ==================================================================
# find_redundant_tie_logic  -  main entry point
# ==================================================================
proc find_redundant_tie_logic { args } {

  # -------- argument parsing --------
  set DO_REMOVE  0
  set OUT        ""
  set MAX_DEPTH  50

  set i 0
  while { $i < [llength $args] } {
    set a [lindex $args $i]
    switch -- $a {
      -remove { set DO_REMOVE 1 }
      -out    { incr i; set OUT       [lindex $args $i] }
      -depth  { incr i; set MAX_DEPTH [lindex $args $i] }
      default { puts "WARNING: Unknown option '$a' -- ignored" }
    }
    incr i
  }

  # -------- open output file --------
  set ::_frtl_fh ""
  if { $OUT ne "" } {
    set ::_frtl_fh [open $OUT w]
  }

  set ts [clock format [clock seconds] -format "%Y-%m-%d %H:%M:%S"]
  _frtl_log "# ============================================================"
  _frtl_log "# Redundant Tie-Logic Report"
  _frtl_log "# Design    : [get_attribute [current_design] full_name]"
  _frtl_log "# Generated : $ts"
  _frtl_log "# Max depth : $MAX_DEPTH flop stages"
  if { $DO_REMOVE } {
    _frtl_log "# Mode      : REMOVE"
  } else {
    _frtl_log "# Mode      : REPORT ONLY"
  }
  _frtl_log "# ============================================================"
  _frtl_log ""

  # ================================================================
  # STEP 1 - Detect tie-high / tie-low source cells
  # ================================================================
  _frtl_log "--- Step 1: Detecting tie-high / tie-low sources ---"

  set tie_filter "ref_name=~*tihi* || ref_name=~*tilo*"
  set tie_cells  [get_cells -quiet -hierarchical -filter $tie_filter]

  set tie_nets   [get_nets -quiet -hierarchical -filter "net_type==tie_high || net_type==tie_low"]

  set n_tie_cells [sizeof_collection $tie_cells]
  set n_tie_nets  [sizeof_collection $tie_nets]
  _frtl_log "  Tie cells (ref_name match) : $n_tie_cells"
  _frtl_log "  Tie nets  (net_type)       : $n_tie_nets"

  if { $n_tie_cells == 0 && $n_tie_nets == 0 } {
    _frtl_log ""
    _frtl_log "  No tie sources found. Exiting."
    if { $::_frtl_fh ne "" } { close $::_frtl_fh; set ::_frtl_fh "" }
    return 0
  }

  # ================================================================
  # STEP 2 - Collect seed cells (direct fanout of tie sources)
  # ================================================================
  _frtl_log ""
  _frtl_log "--- Step 2: Collecting seed cells (direct tie fanout) ---"

  array set seeds {}

  foreach_in_collection tc $tie_cells {
    set opins [get_pins -quiet -of_objects $tc -filter "direction==out"]
    foreach_in_collection op $opins {
      set net [get_nets -quiet -of_objects $op]
      if { [sizeof_collection $net] == 0 } continue
      _frtl_enqueue_fanout $net seeds
    }
  }

  foreach_in_collection tn $tie_nets {
    _frtl_enqueue_fanout $tn seeds
  }

  set n_seeds [array size seeds]
  _frtl_log "  Seed cells (unique)        : $n_seeds"
  _frtl_log ""

  if { $n_seeds == 0 } {
    _frtl_log "  Tie sources drive no downstream logic cells. Exiting."
    if { $::_frtl_fh ne "" } { close $::_frtl_fh; set ::_frtl_fh "" }
    return 0
  }

  # ================================================================
  # STEP 3 - Forward BFS trace for each seed
  # ================================================================
  _frtl_log "--- Step 3: Tracing forward cones ---"
  _frtl_log ""

  set redundant_list {}
  set live_list      {}

  foreach cname [lsort [array names seeds]] {
    set reaches [_frtl_reaches_port $cname $MAX_DEPTH]
    if { $reaches } {
      _frtl_log "  LIVE       $cname"
      lappend live_list $cname
    } else {
      _frtl_log "  REDUNDANT  $cname"
      lappend redundant_list $cname
      if { [info exists ::_frtl_cone($cname)] } {
        foreach cn [lsort $::_frtl_cone($cname)] {
          _frtl_log "    -> $cn"
        }
      }
    }
  }

  # ================================================================
  # STEP 4 - Summary
  # ================================================================
  _frtl_log ""
  _frtl_log "===== SUMMARY ====="
  _frtl_log "  Total seed cells checked : $n_seeds"
  _frtl_log "  Live (reach a port)      : [llength $live_list]"
  _frtl_log "  Redundant (no port path) : [llength $redundant_list]"
  _frtl_log ""

  if { [llength $redundant_list] == 0 } {
    _frtl_log "  ALL CLEAR -- no redundant tie-driven logic found."
  } else {
    _frtl_log "--- Redundant cell list (seed + full fanout cone) ---"
    foreach n $redundant_list {
      _frtl_log "  SEED: $n"
      if { [info exists ::_frtl_cone($n)] } {
        foreach cn [lsort $::_frtl_cone($n)] {
          _frtl_log "    $cn"
        }
      }
    }
    _frtl_log ""
  }

  # ================================================================
  # STEP 5 - Optional removal
  # ================================================================
  set n_removed 0
  set n_failed  0

  if { $DO_REMOVE && [llength $redundant_list] > 0 } {
    _frtl_log "--- Step 5: Removing redundant cells ---"
    foreach cname $redundant_list {
      set rc [get_cells -quiet $cname]
      if { [sizeof_collection $rc] == 0 } continue
      if { [catch {
        set pins [get_pins -quiet -of_objects $rc]
        foreach_in_collection p $pins {
          catch { disconnect_net [get_nets -quiet -of_objects $p] $p }
        }
        remove_cell $rc
        _frtl_log "  REMOVED  $cname"
        incr n_removed
      } err] } {
        _frtl_log "  WARN: could not remove $cname -- $err"
        incr n_failed
      }
    }
    _frtl_log ""
    _frtl_log "  Removed : $n_removed  |  Failed : $n_failed"
    _frtl_log ""
  } elseif { [llength $redundant_list] > 0 } {
    _frtl_log "  (dry-run -- re-run with -remove to delete redundant cells)"
    _frtl_log ""
  }

  if { $::_frtl_fh ne "" } {
    close $::_frtl_fh
    set ::_frtl_fh ""
    puts "Report written to: $OUT"
  }

  return [llength $redundant_list]
}

# ── Auto-run when sourced (report-only mode) ──
puts "Procedures loaded: find_redundant_tie_logic"
puts ""
puts "Usage:"
puts "  find_redundant_tie_logic                     ;# report only"
puts "  find_redundant_tie_logic -remove             ;# report + delete"
puts "  find_redundant_tie_logic -depth 30           ;# custom flop depth"
puts "  find_redundant_tie_logic -out /tmp/red.rpt   ;# save report"
puts ""
puts "Running in report-only mode ..."
puts ""
find_redundant_tie_logic


# ------------------------------------------------------------------
# Global result cache  (persists across calls within the session)
#   ::_frtl_cache(<cell_full_name>)  →  "port" | "noport"
#
# Semantics: "port" means a forward BFS from this cell was able
# to reach at least one primary port; "noport" means it was not.
# ------------------------------------------------------------------
array set ::_frtl_cache {}
array set ::_frtl_cone {}# ------------------------------------------------------------------------------
# _frtl_bool  -  safely convert an FC boolean attribute value to 0 or 1
#   get_attribute returns "", "true", "false", "1", "0" depending on the
#   cell type.  Macros / fillers return "" for is_sequential etc.
# ------------------------------------------------------------------------------
proc _frtl_bool { args } {
  if { [llength $args] == 2 } {
    catch { set val [get_attribute -quiet [lindex $args 0] [lindex $args 1]] } val
  } else {
    set val [lindex $args 0]
  }
  if { $val eq "true" || $val eq "TRUE" || $val eq "1" } { return 1 }
  return 0
}

# ==================================================================
# _frtl_reaches_port  –  forward BFS from a single start cell
#   Returns 1 if any primary port is reachable, 0 otherwise.
#   Stores results in ::_frtl_cache for both the start cell and
#   every intermediate cell discovered during this BFS.
# ==================================================================
proc _frtl_reaches_port { start_cell max_depth } {

  set start_name [get_attribute $start_cell full_name]

  # fast path — already known
  if { [info exists ::_frtl_cache($start_name)] } {
    return [expr { $::_frtl_cache($start_name) eq "port" }]
  }

  # BFS queue entries: {cell depth}
  set queue      [list [list $start_cell 0]]
  array set vis  {}                 ;# visited in THIS BFS run
  set vis($start_name) 1
  set all_visited [list $start_name]  ;# track for bulk-cache on exit

  set found_port 0

  while { [llength $queue] > 0 && !$found_port } {
    set entry    [lindex $queue 0]
    set queue    [lrange $queue 1 end]
    set cur_cell [lindex $entry 0]
    set depth    [lindex $entry 1]

    # ── iterate every output pin of the current cell ──
    set out_pins [get_pins -quiet -of_objects $cur_cell -filter "direction==out"]

    foreach_in_collection opin $out_pins {

      set net [get_nets -quiet -of_objects $opin]
      if { [sizeof_collection $net] == 0 } continue

      # ── primary port check ──
      set ports [get_ports -quiet -of_objects $net]
      if { [sizeof_collection $ports] > 0 } {
        set found_port 1
        break
      }

      # ── visit each sink pin on this net ──
      set sinks [get_pins -quiet -of_objects $net \
                   -filter "direction==in || direction==inout"]

      foreach_in_collection spin $sinks {

        set nc [get_cells -quiet -of_objects $spin]
        if { [sizeof_collection $nc] == 0 } continue
        set nc_name [get_attribute $nc full_name]

        # already visited in THIS run
        if { [info exists vis($nc_name)] } continue

        # cache hit from a PREVIOUS run
        if { [info exists ::_frtl_cache($nc_name)] } {
          if { $::_frtl_cache($nc_name) eq "port" } {
            set found_port 1
            break
          }
          # cached "noport" — skip this entire subtree safely
          continue
        }

        set vis($nc_name) 1
        lappend all_visited $nc_name

        set is_seq  [_frtl_bool [get_attribute -quiet $nc is_sequential]]
        set is_icg  [_frtl_bool [get_attribute -quiet $nc is_integrated_clock_gating_cell]]
        set is_comb [_frtl_bool [get_attribute -quiet $nc is_combinational]]
        set is_phys [_frtl_bool [get_attribute -quiet $nc is_physical_only]]

        if { [string match "*/fs_*" $nc_name] || [string match "fs_*" $nc_name] } {
          # fs_* cell -- treat as live boundary (stops BFS)
          set found_port 1
          break
        } elseif { !$is_seq && !$is_icg && !$is_comb && !$is_phys } {
          # Macro cell -- treat as live boundary (stops BFS)
          set found_port 1
          break
        } elseif { $is_seq && !$is_icg } {
          # Flip-flop: advance depth counter; trace Q/QN output
          if { $depth < $max_depth } {
            lappend queue [list $nc [expr {$depth + 1}]]
          }
          # else: depth limit reached — treat as dead end for this branch
        } elseif { $is_icg } {
          # Integrated clock gate: pass-through (same depth)
          lappend queue [list $nc $depth]
        } elseif { $is_comb } {
          # Combinational cell: trace through (same depth)
          lappend queue [list $nc $depth]
        }
        # physical-only / filler: ignore (is_phys == 1)
      }

      if { $found_port } break
    }
  }

  # ── update global cache for all cells seen in this BFS ──
  set result [expr { $found_port ? "port" : "noport" }]
  foreach cname $all_visited {
    # only cache "port" entries eagerly (a "noport" from a depth-limited
    # run could become "port" with a deeper run for another seed)
    if { $found_port } {
      set ::_frtl_cache($cname) "port"
    } elseif { ! [info exists ::_frtl_cache($cname)] } {
      set ::_frtl_cache($cname) "noport"
    }
  }  # store full cone for reporting (only kept for redundant seeds)
  if { !$found_port } { set ::_frtl_cone($start_name) $all_visited }
  return $found_port
}


# ==================================================================
# find_redundant_tie_logic  –  main entry point
# ==================================================================
proc find_redundant_tie_logic { args } {

  # -------- argument parsing --------
  set DO_REMOVE  0
  set OUT        ""
  set MAX_DEPTH  50   ;# max flip-flop pipeline stages to follow

  set i 0
  while { $i < [llength $args] } {
    set a [lindex $args $i]
    switch -- $a {
      -remove { set DO_REMOVE 1 }
      -out    { incr i; set OUT       [lindex $args $i] }
      -depth  { incr i; set MAX_DEPTH [lindex $args $i] }
      default { puts "WARNING: Unknown option '$a' — ignored" }
    }
    incr i
  }

  # -------- output file --------
  set fh ""
  if { $OUT ne "" } { set fh [open $OUT w] }

  proc _log {msg} {
    upvar fh fh
    puts $msg
    if { $fh ne "" } { puts $fh $msg }
  }

  set ts [clock format [clock seconds] -format "%Y-%m-%d %H:%M:%S"]
  _log "# ============================================================"
  _log "# Redundant Tie-Logic Report"
  _log "# Design    : [get_attribute [current_design] full_name]"
  _log "# Generated : $ts"
  _log "# Max depth : $MAX_DEPTH flop stages"
  set _mode_str [expr {$DO_REMOVE ? "REMOVE" : "REPORT ONLY"}]
  _log "# Mode      : $_mode_str"
  _log "# ============================================================"
  _log ""

  # ================================================================
  # STEP 1 — Detect tie-high / tie-low source cells
  # ================================================================
  _log "--- Step 1: Detecting tie-high / tie-low sources ---"

  # Method A: by ref_name patterns
  set tie_cells [get_cells -quiet -hierarchical -filter \
    { ref_name=~*tihi* || ref_name=~*tilo* } ]

  # Method B: nets explicitly typed as tie-high / tie-low
  set tie_nets [get_nets -quiet -hierarchical \
    -filter { net_type==tie_high || net_type==tie_low }]

  set n_tie_cells [sizeof_collection $tie_cells]
  set n_tie_nets  [sizeof_collection $tie_nets]
  _log "  Tie cells (ref_name match) : $n_tie_cells"
  _log "  Tie nets  (net_type)       : $n_tie_nets"

  if { $n_tie_cells == 0 && $n_tie_nets == 0 } {
    _log ""
    _log "  No tie sources found. Exiting."
    if { $fh ne "" } { close $fh }
    return 0
  }

  # ================================================================
  # STEP 2 — Collect seed cells (direct fanout of tie sources)
  # ================================================================
  _log ""
  _log "--- Step 2: Collecting seed cells (direct tie fanout) ---"

  array set seeds {}    ;# key = cell_full_name, value = cell object handle

  # helper: enqueue immediate fanout of a net
  proc _enqueue_net_fanout {net seeds_ref} {
    upvar $seeds_ref seeds
    set sinks [get_pins -quiet -of_objects $net \
                 -filter "direction==in || direction==inout"]
    foreach_in_collection sp $sinks {
      set sc [get_cells -quiet -of_objects $sp]
      if { [sizeof_collection $sc] == 0 } continue
      set is_comb [_frtl_bool $sc is_combinational]
      set is_seq  [_frtl_bool $sc is_sequential]
      set is_icg  [_frtl_bool $sc is_integrated_clock_gating_cell]
      set is_phys [_frtl_bool $sc is_physical_only]
      set sname   [get_attribute $sc full_name]
      if { [string match "*/fs_*" $sname] || [string match "fs_*" $sname] } {
        # fs_* cell -- treat as live boundary, do not seed
        set ::_frtl_cache($sname) "port"
      } elseif { !$is_seq && !$is_icg && !$is_comb && !$is_phys && $sname ne "" } {
        # Macro driven directly by tie -- mark live immediately
        set ::_frtl_cache($sname) "port"
      } elseif { $is_comb || $is_seq } {
        if { ! [info exists seeds($sname)] } {
          set seeds($sname) $sc
        }
      }
    }
  }

  # From tie cells
  foreach_in_collection tc $tie_cells {
    set opins [get_pins -quiet -of_objects $tc -filter "direction==out"]
    foreach_in_collection op $opins {
      set net [get_nets -quiet -of_objects $op]
      if { [sizeof_collection $net] == 0 } continue
      _enqueue_net_fanout $net seeds
    }
  }

  # From tie nets
  foreach_in_collection tn $tie_nets {
    _enqueue_net_fanout $tn seeds
  }

  set n_seeds [array size seeds]
  _log "  Seed cells (unique)        : $n_seeds"
  _log ""

  if { $n_seeds == 0 } {
    _log "  Tie sources drive no downstream logic cells. Exiting."
    if { $fh ne "" } { close $fh }
    return 0
  }

  # ================================================================
  # STEP 3 — Forward BFS trace for each seed
  # ================================================================
  _log "--- Step 3: Tracing forward cones ---"
  _log ""
  _log "  [format %-60s CELL]  RESULT"
  _log "  [string repeat - 70]"

  set redundant_list {}
  set live_list      {}
  set checked        0

  foreach cname [lsort [array names seeds]] {
    set cell [lindex [get_cells -quiet $cname] 0]
    if { $cell eq "" || [sizeof_collection [get_cells -quiet $cname]] == 0 } continue
    incr checked

    # fast path: check cache from a previous call
    if { [info exists ::_frtl_cache($cname)] } {
      if { $::_frtl_cache($cname) eq "port" } {
        _log "  [format %-60s $cname]  LIVE (cached)"
        lappend live_list $cname
      } else {
        _log "  [format %-60s $cname]  REDUNDANT (cached)"
        lappend redundant_list $cname
        if { [info exists ::_frtl_cone($cname)] } {
          foreach cn [lsort $::_frtl_cone($cname)] { _log "    -> $cn" }
        }
      }
      continue
    }

    set reaches [_frtl_reaches_port [get_cells -quiet $cname] $MAX_DEPTH]

    if { $reaches } {
      _log "  [format %-60s $cname]  LIVE"
      lappend live_list $cname
    } else {
      _log "  [format %-60s $cname]  REDUNDANT"
      lappend redundant_list $cname
      if { [info exists ::_frtl_cone($cname)] } {
        foreach cn [lsort $::_frtl_cone($cname)] { _log "    -> $cn" }
      }
    }
  }

  # ================================================================
  # STEP 4 — Report summary
  # ================================================================
  _log ""
  _log "===== SUMMARY ====="
  _log "  Total seed cells checked : $checked"
  _log "  Live (reach a port)      : [llength $live_list]"
  _log "  Redundant (no port path) : [llength $redundant_list]"
  _log ""

  if { [llength $redundant_list] == 0 } {
    _log "  ALL CLEAR — no redundant tie-driven logic found."
  } else {
    _log "--- Redundant cells (seed + full fanout cone) ---"
    foreach n $redundant_list {
      _log "  SEED: $n"
      if { [info exists ::_frtl_cone($n)] } {
        foreach cn [lsort $::_frtl_cone($n)] { _log "    $cn" }
      }
    }
    _log ""
  }

  # ================================================================
  # STEP 5 — Optional removal
  # ================================================================
  set n_removed  0
  set n_failed   0

  if { $DO_REMOVE && [llength $redundant_list] > 0 } {
    _log "--- Step 5: Removing redundant cells ---"
    foreach cname $redundant_list {
      set rc [get_cells -quiet $cname]
      if { [sizeof_collection $rc] == 0 } continue
      # disconnect all pins before removal to avoid dangling net errors
      if { [catch {
        set pins [get_pins -quiet -of_objects $rc]
        foreach_in_collection p $pins {
          catch { disconnect_net [get_nets -quiet -of_objects $p] $p }
        }
        remove_cell $rc
        _log "  REMOVED  $cname"
        incr n_removed
      } err] } {
        _log "  WARN: could not remove $cname — $err"
        incr n_failed
      }
    }
    _log ""
    _log "  Removed : $n_removed  |  Failed : $n_failed"
    _log ""
  } elseif { [llength $redundant_list] > 0 } {
    _log "  (dry-run — re-run with -remove to delete redundant cells)"
    _log ""
  }

  if { $fh ne "" } {
    close $fh
    puts "Report written to: $OUT"
  }

  return [llength $redundant_list]
}


# ── Auto-run when sourced (report-only mode) ──
puts "Procedures loaded: find_redundant_tie_logic  _frtl_reaches_port"
puts ""
puts "Usage:"
puts "  find_redundant_tie_logic                     ;# report only"
puts "  find_redundant_tie_logic -remove             ;# report + delete"
puts "  find_redundant_tie_logic -depth 30           ;# custom flop depth"
puts "  find_redundant_tie_logic -out /tmp/red.rpt   ;# save report"
puts ""
puts "Running in report-only mode ..."
puts ""
find_redundant_tie_logic -out /tmp/red.rpt
