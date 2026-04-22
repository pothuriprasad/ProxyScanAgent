# ============================================================
# check_terminal_port_match.tcl
# Checks whether terminal names on cell instances match the
# corresponding port names defined in the library cell.
# Also reports top-level design port vs. terminal mismatches.
#
# Usage (fc_shell):
#   source check_terminal_port_match.tcl
#   check_terminal_port_match                    ;# full design check
#   check_terminal_port_match -cell <inst_name>  ;# single instance
#   check_terminal_port_match -hier              ;# include hierarchical
# ============================================================

proc check_terminal_port_match { args } {

  # ---------- argument parsing ----------
  set opt_cell  ""
  set opt_hier  0
  set opt_out   ""
  set i 0
  while {$i < [llength $args]} {
    set a [lindex $args $i]
    switch -- $a {
      -cell  { incr i; set opt_cell [lindex $args $i] }
      -hier  { set opt_hier 1 }
      -out   { incr i; set opt_out  [lindex $args $i] }
      default { puts "WARNING: Unknown option '$a' — ignored" }
    }
    incr i
  }

  # ---------- output file ----------
  set use_file [expr {$opt_out ne ""}]
  if {$use_file} {
    set fh [open $opt_out w]
    puts $fh "# Terminal / Port Name Match Report"
    puts $fh "# Generated: [clock format [clock seconds]]"
    puts $fh "# Design   : [get_attribute [current_design] full_name]"
    puts $fh "#[string repeat = 60]"
  }
  proc _emit {msg} [list set use_file $use_file] {
    upvar fh fh
    if {$use_file} { puts $fh $msg }
    puts $msg
  }

  # ---------- helper: log line ----------
  set mismatch_count 0
  set match_count    0
  set skip_count     0

  # ==========================================================
  # SECTION 1 — Top-level design ports vs. connected terminals
  # ==========================================================
  _emit ""
  _emit "===== SECTION 1: Top-Level Port → Terminal Connectivity ====="
  set ports [get_ports -quiet *]
  if {[sizeof_collection $ports] == 0} {
    _emit "  (no top-level ports found)"
  } else {
    foreach_in_collection port $ports {
      set port_name [get_attribute $port name]
      set dir       [get_attribute $port direction]
      # get the net connected to this port
      set net [get_nets -quiet -of_objects $port]
      if {[sizeof_collection $net] == 0} {
        _emit "  WARN  PORT '$port_name' ($dir) — no connected net"
        incr mismatch_count
        continue
      }
      set net_name [get_attribute $net name]
      # check if net name matches port name (they should be the same in
      # a well-formed design; mismatches indicate renaming issues)
      if {$net_name ne $port_name} {
        _emit "  MISMATCH  PORT '$port_name' ($dir) → net '$net_name'"
        incr mismatch_count
      } else {
        incr match_count
      }
    }
    _emit "  Ports checked : [sizeof_collection $ports]  |  Mismatches: $mismatch_count  |  OK: $match_count"
  }

  # ==========================================================
  # SECTION 2 — Instance pin (terminal) name vs. lib cell port
  # ==========================================================
  _emit ""
  _emit "===== SECTION 2: Instance Terminal vs. Lib Cell Port Names ====="

  if {$opt_cell ne ""} {
    set cells [get_cells -quiet $opt_cell]
  } elseif {$opt_hier} {
    set cells [get_cells -quiet -hierarchical -filter "is_hierarchical==false"]
  } else {
    # default: leaf cells of current level only
    set cells [get_cells -quiet -filter "is_hierarchical==false"]
  }

  if {[sizeof_collection $cells] == 0} {
    _emit "  (no cells found with given options)"
  } else {
    set total_cells  [sizeof_collection $cells]
    set cell_mismatch 0
    set cell_ok       0

    foreach_in_collection cell $cells {
      set cell_name [get_attribute $cell full_name]
      set lib_cell  [get_attribute $cell ref_name]

      # get pins on the instance
      set inst_pins [get_pins -quiet -of_objects $cell]
      if {[sizeof_collection $inst_pins] == 0} {
        incr skip_count
        continue
      }

      # get ports on the lib cell
      set lib_ports [get_lib_pins -quiet "${lib_cell}/*"]
      if {[sizeof_collection $lib_ports] == 0} {
        incr skip_count
        continue
      }

      # build set of lib port base-names
      set lib_names {}
      foreach_in_collection lp $lib_ports {
        lappend lib_names [get_attribute $lp base_name]
      }

      # compare each instance pin against lib port list
      set cell_has_mismatch 0
      foreach_in_collection pin $inst_pins {
        set pin_base [get_attribute $pin base_name]
        if {[lsearch -exact $lib_names $pin_base] < 0} {
          _emit "  MISMATCH  cell='$cell_name'  lib='$lib_cell'  pin='$pin_base'  (not in lib ports)"
          incr mismatch_count
          set cell_has_mismatch 1
        }
      }
      if {$cell_has_mismatch} {
        incr cell_mismatch
      } else {
        incr cell_ok
      }
    }
    _emit "  Cells checked : $total_cells  |  Mismatch cells: $cell_mismatch  |  OK cells: $cell_ok  |  Skipped: $skip_count"
  }

  # ==========================================================
  # SECTION 3 — Hierarchical block port vs. parent connectivity
  # ==========================================================
  _emit ""
  _emit "===== SECTION 3: Hierarchy Boundary Port ↔ Terminal Match ====="
  set hier_cells [get_cells -quiet -filter "is_hierarchical==true"]
  if {[sizeof_collection $hier_cells] == 0} {
    _emit "  (no hierarchical cells at current level)"
  } else {
    set h_mismatch 0
    set h_ok       0
    foreach_in_collection hcell $hier_cells {
      set hname [get_attribute $hcell full_name]
      set hpins [get_pins -quiet -of_objects $hcell]
      foreach_in_collection hpin $hpins {
        set pin_name [get_attribute $hpin base_name]
        # check if a matching port exists inside the block
        set inner_port [get_ports -quiet -of_objects \
                          [get_cells -quiet $hname] $pin_name]
        if {[sizeof_collection $inner_port] == 0} {
          _emit "  MISMATCH  hier='$hname'  terminal='$pin_name'  → no matching inner port"
          incr h_mismatch
        } else {
          incr h_ok
        }
      }
    }
    _emit "  Hier interfaces checked — Mismatches: $h_mismatch  |  OK: $h_ok"
  }

  # ==========================================================
  # SUMMARY
  # ==========================================================
  _emit ""
  _emit "===== SUMMARY ====="
  set total_issues [expr {$mismatch_count + $h_mismatch}]
  if {$total_issues == 0} {
    _emit "  ALL CLEAR — no terminal/port name mismatches found."
  } else {
    _emit "  TOTAL MISMATCHES : $total_issues"
    _emit "  Review lines marked MISMATCH / WARN above."
  }
  _emit ""

  if {$use_file} {
    close $fh
    puts "Report written to: $opt_out"
  }

  return $total_issues
}

# ── Auto-run if sourced directly ──
puts "Procedure 'check_terminal_port_match' loaded."
puts "Usage examples:"
puts "  check_terminal_port_match                              ;# all leaf cells at current level"
puts "  check_terminal_port_match -hier                       ;# all leaf cells hierarchically"
puts "  check_terminal_port_match -cell u_core/u_ff0          ;# single instance"
puts "  check_terminal_port_match -hier -out /tmp/tp_rpt.txt  ;# save to file"
