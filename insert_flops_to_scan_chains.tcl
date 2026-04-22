#!/bin/tcsh
# Script to insert new flops into existing scan chains
# Compatible with Fusion Compiler X-2025.06-SP2
#
# Usage: source insert_flops_to_scan_chains.tcl
#        insert_flops_to_scan_chains <existing_chains_file> <new_flops_file> <output_file>
#
# Example: insert_flops_to_scan_chains <chain_file> <new_flops> <output>
#
# SCAN CHAIN REWIRING LOGIC:
# ---------------------------
# For each new flop, the script performs the following rewiring:
#
# BEFORE:
#   existing_flop[SO] ---net---> [SI]next_flop
#
# AFTER:
#   existing_flop[SO] ---new_net---> [SI]new_flop[SO] ---original_net---> [SI]next_flop
#
# Steps:
#   1. Find existing_flop's SO pin and the net it drives
#   2. Identify all receivers on that net (next_flop's SI pin)
#   3. Disconnect existing_flop's SO from the original net
#   4. Create new net: existing_flop/SO -> new_flop/SI
#   5. Connect new_flop/SO -> original net (to reach next_flop)

# ------------------------------------------------------------------
# Helper: return scan-chain length contribution in "bits" for a cell
# (Used only for NEW flops; existing chains file is already bit-expanded)
# ------------------------------------------------------------------
proc get_scan_bits_for_cell {cell_obj_or_name} {

    # Try to interpret input as a cell name first.
    # If it resolves, use that resolved object. Otherwise, treat it as already an object/collection.
    set resolved [get_cells -quiet $cell_obj_or_name]
    if {[sizeof_collection $resolved] > 0} {
        set cell_obj $resolved
    } else {
        set cell_obj $cell_obj_or_name
    }

    if {[sizeof_collection $cell_obj] == 0} {
        return 1
    }

    set w [get_attribute -quiet $cell_obj multibit_width]

    if {$w == ""} {
        return 1
    }

    # Seen in practice: multibit_width can be 0; treat as 1
    if {$w == 0} {
        puts "WARNING => [get_object_name $cell_obj] [get_object_name [get_attribute $cell_obj lib_cell]] has multibit_width=0 assuming 1"
        return 1
    }

    return $w
}

proc insert_flops_to_scan_chains {existing_chains_file new_flops_file output_file} {

    puts ""
    puts "========================================"
    puts "SCAN CHAIN INSERTION SCRIPT"
    puts "========================================"
    puts "Existing chains file: $existing_chains_file"
    puts "New flops file: $new_flops_file"
    puts "Output file: $output_file"
    puts ""

    #set MAX_CHAIN_LENGTH 395
    set MAX_CHAIN_LENGTH 280
    set STEP_SIZE 50.0 ;# 50 microns
    set MAX_ITERATIONS 100

    # -------------------------------------------
    # STEP 1: Parse existing scan chains file
    # -------------------------------------------
    puts "STEP 1: Parsing existing scan chains..."

    array set chain_lengths {}
    array set chain_flops {}
    set total_existing_flops 0

    set fh [open $existing_chains_file r]
    while {[gets $fh line] >= 0} {
        set line [string trim $line]
        if {$line == ""} continue

        # Split by comma: chain_name,flop_name
        set parts [split $line ","]
        if {[llength $parts] != 2} continue

        set chain_name [string trim [lindex $parts 0]]
        set flop_name  [string trim [lindex $parts 1]]

        # Track chain length by OCCURRENCES (file is already bit-expanded)
        if {![info exists chain_lengths($chain_name)]} {
            set chain_lengths($chain_name) 0
        }
        incr chain_lengths($chain_name)

        # Store flop->chain mapping
        set chain_flops($flop_name) $chain_name
        incr total_existing_flops
    }
    close $fh

    set num_chains [array size chain_lengths]
    puts "  Found $num_chains scan chains"
    puts "  Total existing flops (lines): $total_existing_flops"

    # Print chain length summary
    puts ""
    puts "Current chain lengths (bit-expanded count):"
    foreach {chain_name length} [array get chain_lengths] {
        puts "  $chain_name: $length"
    }
    puts ""

    # -------------------------------------------
    # STEP 2: Read new flops list
    # -------------------------------------------
    puts "STEP 2: Reading new flops list..."

    set new_cells [list]
    set fh [open $new_flops_file r]
    while {[gets $fh line] >= 0} {
        set line [string trim $line]
        if {$line == ""} continue
        lappend new_cells $line
    }
    close $fh

    puts "  Found [llength $new_cells] new cells"
    puts ""

    # Filter for sequential cells (flops) only
    set new_flops [list]
    puts "  Filtering for sequential cells (flops)..."
    foreach cell_name $new_cells {
        set cell_obj [get_cells -quiet $cell_name]
        if {[sizeof_collection $cell_obj] > 0} {
            set is_seq [get_attribute -quiet $cell_obj is_sequential]
            if {$is_seq == "true"} {
                lappend new_flops $cell_name
            }
        }
    }

    puts "  Found [llength $new_flops] new flops to insert"
    puts ""

    # -------------------------------------------
    # STEP 3: Insert each new flop into scan chain
    # -------------------------------------------
    puts "STEP 3: Inserting new flops into scan chains..."
    puts ""

    set out_fh [open $output_file w]
    puts $out_fh "# Scan Chain Insertion Report"
    puts $out_fh "# Generated: [date]"
    puts $out_fh ""
    puts $out_fh "# Format: new_flop,target_chain,nearest_existing_flop,distance,rewire_status"
    puts $out_fh "# Rewire Status: REWIRED = successful pin reconnection, REWIRE_FAILED = insertion planned but pin connection failed"
    puts $out_fh ""

    set inserted_count 0
    set failed_count 0
    set processed_count 0
    set rewired_count 0
    set rewire_failed_count 0

    foreach new_flop $new_flops {
        incr processed_count

        # Get the new flop object
        set new_flop_obj [get_cells -quiet $new_flop]
        if {[sizeof_collection $new_flop_obj] == 0} {
            puts "  WARNING: Cell not found in design"
            incr failed_count
            puts $out_fh "# FAILED: $new_flop (not found in design)"
            continue
        }

        # Multibit-aware contribution of the NEW flop (in scan bits)
        # (existing file already expanded; new flops file typically is not)
        set new_flop_bits [get_scan_bits_for_cell $new_flop_obj]

        # Get bbox and origin of new flop
        set bbox   [get_attribute -quiet $new_flop_obj bbox]
        set origin [get_attribute -quiet $new_flop_obj origin]

        if {$bbox == "" || $origin == ""} {
            puts "  WARNING: Cannot get bbox/origin for new flop"
            incr failed_count
            puts $out_fh "# FAILED: $new_flop (no bbox/origin)"
            continue
        }

        set ll_coords [lindex $bbox 0]
        set ur_coords [lindex $bbox 1]
        set ll_x [lindex $ll_coords 0]
        set ll_y [lindex $ll_coords 1]
        set ur_x [lindex $ur_coords 0]
        set ur_y [lindex $ur_coords 1]

        set new_x [lindex $origin 0]
        set new_y [lindex $origin 1]

        puts "  Origin: ($new_x, $new_y)"
        puts "  New flop scan bits: $new_flop_bits"

        # Search for nearest existing scan chain flop with capacity
        set expansion 0.0
        set found_target 0
        set best_flop ""
        set best_chain ""
        set best_distance -1

        echo "PRASAD Seraching for flops near to : [get_object_name $new_flop_obj]"

        for {set iter 0} {$iter < $MAX_ITERATIONS} {incr iter} {

            # Expand bbox
            set search_ll_x [expr {$ll_x - $expansion}]
            set search_ll_y [expr {$ll_y - $expansion}]
            set search_ur_x [expr {$ur_x + $expansion}]
            set search_ur_y [expr {$ur_y + $expansion}]

            if {$iter > 0} {
                puts "  Iteration $iter: Searching within ${expansion}um radius..."
            }

            # Query for sequential cells within expanded bbox
            set nearby_flops [get_cells -quiet -within [list [list $search_ll_x $search_ll_y] \
                                                              [list $search_ur_x $search_ur_y]] \
                                       -filter "is_sequential == true"]

            # Remove the new flop itself
            set nearby_flops [remove_from_collection $nearby_flops $new_flop_obj]

            set num_nearby [sizeof_collection $nearby_flops]

            if {$num_nearby > 0} {
                foreach_in_collection flop $nearby_flops {
                    set flop_name [get_attribute $flop full_name]

                    # Check if this flop is in existing scan chains
                    if {[info exists chain_flops($flop_name)]} {
                        set chain_name $chain_flops($flop_name)

                        # Capacity check (existing chain_lengths is bit-expanded count)
                        if {[expr {$chain_lengths($chain_name) + $new_flop_bits}] <= $MAX_CHAIN_LENGTH} {

                            # Calculate distance
                            set flop_origin [get_attribute $flop origin]
                            set flop_x [lindex $flop_origin 0]
                            set flop_y [lindex $flop_origin 1]

                            set dx [expr {abs($flop_x - $new_x)}]
                            set dy [expr {abs($flop_y - $new_y)}]
                            set distance [expr {$dx + $dy}]

                            if {$best_distance < 0 || $distance < $best_distance} {
                                set best_distance $distance
                                set best_flop $flop_name
                                set best_chain $chain_name
                                set found_target 1
                            }
                        }
                    }
                }

                if {$found_target} { break }
            }

            set expansion [expr {$expansion + $STEP_SIZE}]
        }

        # Insert into chain if target found
        if {$found_target} {
            puts "  SUCCESS: Found target in $best_chain"
            puts "  Nearest flop: $best_flop"
            puts "  Distance: ${best_distance}um"
            puts "  Chain length before: $chain_lengths($best_chain)"

            # -------------------------------------------------------
            # Perform scan chain re-wiring
            # -------------------------------------------------------
            puts "  Reconnecting scan chain pins..."

            set rewire_success 1

            set best_flop_obj [get_cells -quiet $best_flop]

            if {[sizeof_collection $best_flop_obj] > 0} {

                set so_pin [get_pins -quiet -of_objects $best_flop_obj -filter "name==so"]
                echo "Old_so_pin : [get_object_name $so_pin]"

                set si_pin [filter_collection [all_connected -leaf [get_nets -of $so_pin]] "direction==in"]
                echo "Old_si_pin : [get_object_name $si_pin]"

                set new_si_pin [get_pins -quiet -of_objects $new_flop_obj -filter "name==si"]
                echo "new_si_pin : [get_object_name $new_si_pin]"

                set new_so_pin [get_pins -quiet -of_objects $new_flop_obj -filter "name==so"]

                set new_ssb_pin [get_pins -quiet -of_objects $new_flop_obj -filter "name==ssb"]
                set ssb_pin     [get_pins -quiet -of_objects $best_flop_obj -filter "name==ssb"]

                if {[sizeof_collection $so_pin] > 0 && [sizeof_collection $new_si_pin] > 0 && [sizeof_collection $new_so_pin] > 0} {

                    set so_net [get_nets -quiet -of_objects $so_pin]

                    if {[sizeof_collection $so_net] > 0} {

                        set so_net_name [get_attribute $so_net full_name]
                        puts "    Original SO net: $so_net_name"

                        set net_pins [get_pins -quiet -of_objects $so_net -filter "direction == in"]

                        disconnect_net -net $so_net $so_pin
                        puts "    Disconnected $best_flop/SO from original net"

                        set new_net_name "${best_flop}_to_${new_flop}_scan"
                        regsub -all {/} $new_net_name {_} new_net_name

                        disconnect_net -net [get_nets -of $new_ssb_pin] $new_ssb_pin
                        connect_net -net [get_nets -of $ssb_pin] $new_ssb_pin
                        puts "    Connected $best_flop/ssb -> $new_flop/ssb"

                        create_net $new_net_name
                        disconnect_net -net [get_nets -of $new_si_pin] $new_si_pin
                        connect_net -net $new_net_name "$so_pin $new_si_pin"
                        puts "    Created new net: $new_net_name"
                        puts "    Connected $best_flop/so -> $new_flop/si"

                        if {[sizeof_collection $net_pins] > 0} {
                            if {[sizeof_collection [get_nets -of $new_so_pin]]} {disconnect_net -net [get_nets -of $new_so_pin] $new_so_pin}
                            echo [get_object_name $new_so_pin] [get_object_name $si_pin]
                            connect_pin -driver $new_so_pin $si_pin -non_incremental
                            puts "    Connected $new_flop/SO -> $si_pin"
                        } else {
                            if {[sizeof_collection [get_nets -of $new_so_pin]]} {disconnect_net -net [get_nets -of $new_so_pin] $new_so_pin}
                            connect_pin -driver $new_so_pin $si_pin -non_incremental
                            puts "    Connected $new_flop/SO -> $si_pin"
                        }

                        puts "  ✓ Scan chain rewiring complete"

                    } else {
                        puts "  WARNING: Could not find net on existing flop SO pin"
                        set rewire_success 0
                    }

                } else {
                    puts "  WARNING: Could not find scan pins (SO/SI)"
                    puts "    Found SO: [sizeof_collection $so_pin]"
                    puts "    Found SI: [sizeof_collection $new_si_pin]"
                    puts "    Found new SO: [sizeof_collection $new_so_pin]"
                    set rewire_success 0
                }

            } else {
                puts "  WARNING: Could not get best flop object for rewiring"
                set rewire_success 0
            }

            # Update chain length by NEW flop bits
            incr chain_lengths($best_chain) $new_flop_bits
            puts "  Chain length after: $chain_lengths($best_chain)"

            if {$rewire_success} {
                puts $out_fh "$new_flop,$best_chain,$best_flop,$best_distance,REWIRED"
                incr rewired_count
            } else {
                puts $out_fh "$new_flop,$best_chain,$best_flop,$best_distance,REWIRE_FAILED"
                incr rewire_failed_count
            }

            incr inserted_count
        } else {
            puts "  FAILED: No suitable chain found within search radius"
            incr failed_count
            puts $out_fh "# FAILED: $new_flop (no suitable chain found)"
        }

        puts ""
    }

    # -------------------------------------------
    # STEP 4: Summary and final chain lengths
    # -------------------------------------------
    puts $out_fh ""
    puts $out_fh "# ========================================"
    puts $out_fh "# SUMMARY"
    puts $out_fh "# ========================================"
    puts $out_fh "# Total new flops to insert: [llength $new_flops]"
    puts $out_fh "# Successfully inserted: $inserted_count"
    puts $out_fh "# - Rewired successfully: $rewired_count"
    puts $out_fh "# - Rewire failed: $rewire_failed_count"
    puts $out_fh "# Failed to find chain: $failed_count"
    puts $out_fh ""
    puts $out_fh "# ========================================"
    puts $out_fh "# FINAL CHAIN LENGTHS"
    puts $out_fh "# ========================================"

    foreach {chain_name length} [lsort -dictionary [array get chain_lengths]] {
        puts $out_fh "# $chain_name: $length"
        if {$length > $MAX_CHAIN_LENGTH} {
            puts $out_fh "# WARNING: Chain $chain_name exceeds maximum length!"
        }
    }

    close $out_fh

    puts "========================================"
    puts "INSERTION COMPLETE"
    puts "========================================"
    puts "Total new flops to insert: [llength $new_flops]"
    puts "Successfully inserted: $inserted_count"
    puts "  - Rewired successfully: $rewired_count"
    puts "  - Rewire failed: $rewire_failed_count"
    puts "Failed to find chain: $failed_count"
    puts ""
    puts "Output file: $output_file"
    puts "========================================"
    puts ""

    set overflow_chains [list]
    foreach {chain_name length} [array get chain_lengths] {
        if {$length > $MAX_CHAIN_LENGTH} {
            lappend overflow_chains $chain_name
        }
    }

    if {[llength $overflow_chains] > 0} {
        puts "WARNING: The following chains exceed maximum length ($MAX_CHAIN_LENGTH):"
        foreach chain_name $overflow_chains {
            puts "  $chain_name: $chain_lengths($chain_name)"
        }
    } else {
        puts "✓ All chains are within maximum length constraint"
    }

    return [list $inserted_count $failed_count]
}

# Helper procedure to generate scan chain insertion commands
proc generate_scan_insertion_commands {insertion_report_file output_tcl_file} {

    puts "Generating scan chain insertion commands..."

    set out_fh [open $output_tcl_file w]

    puts $out_fh "# Scan Chain Insertion Commands"
    puts $out_fh "# Generated: [date]"
    puts $out_fh "# Source this file in Fusion Compiler to insert new flops into scan chains"
    puts $out_fh ""

    set fh [open $insertion_report_file r]
    set count 0
    while {[gets $fh line] >= 0} {
        set line [string trim $line]

        # Skip comments and empty lines
        if {$line == "" || [string index $line 0] == "#"} continue

        # Parse: new_flop,target_chain,nearest_existing_flop,distance
        set parts [split $line ","]
        if {[llength $parts] != 4} continue

        set new_flop     [string trim [lindex $parts 0]]
        set target_chain [string trim [lindex $parts 1]]
        set nearest_flop [string trim [lindex $parts 2]]

        incr count

        # Generate insertion command
        puts $out_fh "# Insert $new_flop into $target_chain near $nearest_flop"
        puts $out_fh "# This would require scan chain reordering commands"
        puts $out_fh ""
    }
    close $fh
    close $out_fh

    puts "Generated $count insertion commands in: $output_tcl_file"
}

puts "INFO: Loaded scan chain insertion procedures"
puts ""
puts "Usage:"
puts "  insert_flops_to_scan_chains <existing_chains_file> <new_flops_file> <output_file>"
puts ""
puts "Example:"
puts "  insert_flops_to_scan_chains \\"
puts "    /nfs/site/disks/zsc14.xne_rrfd.sd.004/vprasadp/flops_info_par_base_fabric_slice_0.txt \\"
puts "    /nfs/site/disks/zsc14.xne_rrfd.sd.029/npothura/1P0_Final/slice_0/Run_35a_Signoff_WARD_1/runs/par_base_fabric_slice_0/1278.6/apr_fc/Func_eco_new_cell_list.txt \\"
puts "    scan_chain_insertion_report.txt"
puts ""
puts "Scan Chain Rewiring Process:"
puts "  1. For each new flop, find nearest existing scan chain flop with capacity"
puts "  2. Disconnect existing_flop's SO pin from its current net"
puts "  3. Create new connection: existing_flop/SO -> new_flop/SI"
puts "  4. Connect new_flop/SO to the original net (preserving downstream connections)"
puts "  5. Result: New flop inserted into the middle of the scan chain"
puts ""
puts "Visual:"
puts "  BEFORE: Flop_A/SO----net_1---->SI/Flop_B"
puts "  AFTER:  Flop_A/SO--new_net-->SI/NEW_FLOP/SO----net_1---->SI/Flop_B"
puts ""
