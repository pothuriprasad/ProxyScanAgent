#!/usr/bin/env tclsh
################################################################################
# Script: connect_new_flops_to_scan_chains.tcl
# Purpose: Insert new flops into existing scan chains based on physical proximity
#          while respecting maximum chain length of 395
#
# Inputs:
#   1. File with existing scan chain information (chain_name,flop_name)
#   2. File with new flops to be inserted
#
# Algorithm:
#   - For each new flop, find nearest existing flop in a chain with space
#   - Connect new flop between found flop and its successor
#   - Expand search window if no suitable flop found
################################################################################

# Configuration
set MAX_CHAIN_LENGTH 395
set INITIAL_BBOX_EXPANSION 50.0  ;# Initial expansion in microns
set BBOX_INCREMENT 50.0          ;# Increment for each iteration
set MAX_BBOX_EXPANSION 500.0     ;# Maximum bbox expansion

# Input files
set scan_chain_file "/nfs/site/disks/zsc14.xne_rrfd.sd.004/vprasadp/flops_info_par_base_fabric_slice_0.txt"
set new_flops_file "/nfs/site/disks/zsc14.xne_rrfd.sd.029/npothura/1P0_Final/slice_0/Run_35a_Signoff_WARD_1/runs/par_base_fabric_slice_0/1278.6/apr_fc/Func_eco_new_cell_list.txt"
set output_report "scan_chain_insertion_report.rpt"

################################################################################
# Function: parse_scan_chain_file
# Parse the input file and build chain information
################################################################################
proc parse_scan_chain_file {filename} {
    global chain_flops chain_lengths
    
    # Initialize data structures
    array set chain_flops {}
    array set chain_lengths {}
    
    puts "INFO: Parsing scan chain file: $filename"
    
    if {[catch {open $filename r} fh]} {
        puts "ERROR: Cannot open file $filename"
        return -1
    }
    
    set line_num 0
    while {[gets $fh line] >= 0} {
        incr line_num
        
        # Skip empty lines
        if {[string trim $line] == ""} {
            continue
        }
        
        # Parse CSV: chain_name,flop_name
        set fields [split $line ","]
        if {[llength $fields] != 2} {
            puts "WARNING: Line $line_num has unexpected format: $line"
            continue
        }
        
        set chain_name [string trim [lindex $fields 0]]
        set flop_name [string trim [lindex $fields 1]]
        
        # Add flop to chain
        if {![info exists chain_flops($chain_name)]} {
            set chain_flops($chain_name) [list]
            set chain_lengths($chain_name) 0
        }
        
        lappend chain_flops($chain_name) $flop_name
        incr chain_lengths($chain_name)
    }
    
    close $fh
    
    # Print summary
    set num_chains [array size chain_flops]
    puts "INFO: Parsed $num_chains scan chains with [expr $line_num - 1] total flops"
    
    # Show chain length distribution
    puts "\nChain Length Summary:"
    puts [format "%-20s %10s" "Chain Name" "Length"]
    puts [string repeat "-" 32]
    
    set chain_names [lsort [array names chain_lengths]]
    foreach chain $chain_names {
        puts [format "%-20s %10d" $chain $chain_lengths($chain)]
    }
    
    return 0
}

################################################################################
# Function: read_new_flops
# Read the list of new flops to insert
################################################################################
proc read_new_flops {filename} {
    puts "\nINFO: Reading new flops from: $filename"
    
    if {[catch {open $filename r} fh]} {
        puts "ERROR: Cannot open file $filename"
        return {}
    }
    
    set new_flops [list]
    while {[gets $fh line] >= 0} {
        set flop_name [string trim $line]
        if {$flop_name != ""} {
            lappend new_flops $flop_name
        }
    }
    
    close $fh
    puts "INFO: Found [llength $new_flops] new flops to insert"
    
    return $new_flops
}

################################################################################
# Function: get_flop_bbox
# Get the bounding box of a flop instance
################################################################################
proc get_flop_bbox {flop_name} {
    # Check if flop exists in design
    if {[sizeof_collection [get_cells -quiet $flop_name]] == 0} {
        puts "WARNING: Flop $flop_name not found in design"
        return {}
    }
    
    # Get bounding box coordinates
    set bbox [get_attribute [get_cells $flop_name] bbox]
    
    if {$bbox == ""} {
        puts "WARNING: Cannot get bbox for $flop_name"
        return {}
    }
    
    return $bbox
}

################################################################################
# Function: expand_bbox
# Expand a bounding box by specified amount in all directions
################################################################################
proc expand_bbox {bbox expansion} {
    # bbox format: {{x1 y1} {x2 y2}}
    lassign $bbox lower upper
    lassign $lower x1 y1
    lassign $upper x2 y2
    
    set new_x1 [expr {$x1 - $expansion}]
    set new_y1 [expr {$y1 - $expansion}]
    set new_x2 [expr {$x2 + $expansion}]
    set new_y2 [expr {$y2 + $expansion}]
    
    return [list [list $new_x1 $new_y1] [list $new_x2 $new_y2]]
}

################################################################################
# Function: query_flops_in_bbox
# Query all flop-type cells within a bounding box
################################################################################
proc query_flops_in_bbox {bbox} {
    lassign $bbox lower upper
    lassign $lower x1 y1
    lassign $upper x2 y2
    
    # Query cells in the region - filter for sequential cells (flops)
    set cells [get_cells -quiet -hier -filter "bbox_llx >= $x1 && bbox_lly >= $y1 && bbox_urx <= $x2 && bbox_ury <= $y2 && is_sequential == true"]
    
    return $cells
}

################################################################################
# Function: find_nearest_available_flop
# Find nearest flop from existing chains that has room for insertion
################################################################################
proc find_nearest_available_flop {new_flop_name existing_flop_names} {
    global chain_lengths MAX_CHAIN_LENGTH
    
    # Get bbox of new flop
    set new_bbox [get_flop_bbox $new_flop_name]
    if {[llength $new_bbox] == 0} {
        return ""
    }
    
    lassign $new_bbox lower upper
    lassign $lower x1 y1
    lassign $upper x2 y2
    set new_cx [expr {($x1 + $x2) / 2.0}]
    set new_cy [expr {($y1 + $y2) / 2.0}]
    
    set min_distance 999999999.0
    set closest_flop ""
    set closest_chain ""
    
    # Check each existing flop
    foreach flop $existing_flop_names {
        # Get chain name for this flop
        set chain_name [get_chain_for_flop $flop]
        if {$chain_name == ""} {
            continue
        }
        
        # Check if chain has room
        if {$chain_lengths($chain_name) >= $MAX_CHAIN_LENGTH} {
            continue
        }
        
        # Get flop location
        set flop_bbox [get_flop_bbox $flop]
        if {[llength $flop_bbox] == 0} {
            continue
        }
        
        lassign $flop_bbox f_lower f_upper
        lassign $f_lower fx1 fy1
        lassign $f_upper fx2 fy2
        set fx [expr {($fx1 + $fx2) / 2.0}]
        set fy [expr {($fy1 + $fy2) / 2.0}]
        
        # Calculate distance
        set dx [expr {$fx - $new_cx}]
        set dy [expr {$fy - $new_cy}]
        set distance [expr {sqrt($dx * $dx + $dy * $dy)}]
        
        if {$distance < $min_distance} {
            set min_distance $distance
            set closest_flop $flop
            set closest_chain $chain_name
        }
    }
    
    return [list $closest_flop $closest_chain $min_distance]
}

################################################################################
# Function: get_chain_for_flop
# Find which chain a flop belongs to
################################################################################
proc get_chain_for_flop {flop_name} {
    global chain_flops
    
    foreach chain [array names chain_flops] {
        if {[lsearch -exact $chain_flops($chain) $flop_name] >= 0} {
            return $chain
        }
    }
    
    return ""
}

################################################################################
# Function: connect_flop_to_chain
# Connect a new flop between an existing flop and its successor
################################################################################
proc connect_flop_to_chain {new_flop existing_flop chain_name} {
    global chain_flops chain_lengths
    
    puts "  Connecting $new_flop to chain $chain_name via $existing_flop"
    
    # Check if flops exist
    if {[sizeof_collection [get_cells -quiet $new_flop]] == 0} {
        puts "  ERROR: New flop $new_flop not found"
        return 0
    }
    
    if {[sizeof_collection [get_cells -quiet $existing_flop]] == 0} {
        puts "  ERROR: Existing flop $existing_flop not found"
        return 0
    }
    
    # Get scan out pin of existing flop
    set so_pin [get_pins -quiet -of_objects [get_cells $existing_flop] -filter "pin_direction == out && (name =~ */SO || name =~ */Q)"]
    
    if {[sizeof_collection $so_pin] == 0} {
        puts "  WARNING: Cannot find SO pin for $existing_flop"
        return 0
    }
    
    # Get the net connected to existing flop's SO
    set orig_net [get_nets -quiet -of_objects $so_pin]
    
    if {[sizeof_collection $orig_net] == 0} {
        puts "  WARNING: No net found on SO pin of $existing_flop"
        return 0
    }
    
    set orig_net_name [get_object_name $orig_net]
    
    # Get all receivers on this net (next flop's SI)
    set receivers [get_pins -quiet -of_objects $orig_net -filter "pin_direction == in"]
    
    # Get new flop's SI and SO pins
    set new_si [get_pins -quiet -of_objects [get_cells $new_flop] -filter "pin_direction == in && (name =~ */SI || name =~ */D)"]
    set new_so [get_pins -quiet -of_objects [get_cells $new_flop] -filter "pin_direction == out && (name =~ */SO || name =~ */Q)"]
    
    if {[sizeof_collection $new_si] == 0 || [sizeof_collection $new_so] == 0} {
        puts "  WARNING: Cannot find SI/SO pins for $new_flop"
        return 0
    }
    
    # Create new net name
    set new_net_name "${existing_flop}_to_${new_flop}_scan"
    
    # Disconnect existing flop's SO from original net
    if {[catch {
        disconnect_net -objects [get_object_name $so_pin] $orig_net_name
    } err]} {
        puts "  ERROR: Failed to disconnect: $err"
        return 0
    }
    
    # Create new net and connect: existing_flop/SO -> new_flop/SI
    if {[catch {
        create_net $new_net_name
        connect_net $new_net_name [list [get_object_name $so_pin] [get_object_name $new_si]]
    } err]} {
        puts "  ERROR: Failed to create new connection: $err"
        return 0
    }
    
    # Connect new_flop/SO to original net (preserves connection to next flop)
    if {[catch {
        connect_net $orig_net_name [get_object_name $new_so]
    } err]} {
        puts "  ERROR: Failed to connect to original net: $err"
        return 0
    }
    
    # Update chain tracking
    set idx [lsearch -exact $chain_flops($chain_name) $existing_flop]
    if {$idx >= 0} {
        set chain_flops($chain_name) [linsert $chain_flops($chain_name) [expr {$idx + 1}] $new_flop]
    } else {
        lappend chain_flops($chain_name) $new_flop
    }
    incr chain_lengths($chain_name)
    
    puts "  SUCCESS: Inserted $new_flop into $chain_name (new length: $chain_lengths($chain_name))"
    return 1
}

################################################################################
# Function: insert_new_flop
# Insert a new flop into an appropriate scan chain
################################################################################
proc insert_new_flop {new_flop} {
    global chain_flops chain_lengths MAX_CHAIN_LENGTH
    global INITIAL_BBOX_EXPANSION BBOX_INCREMENT MAX_BBOX_EXPANSION
    
    puts "\nProcessing new flop: $new_flop"
    
    # Get flop bbox
    set bbox [get_flop_bbox $new_flop]
    if {[llength $bbox] == 0} {
        puts "  ERROR: Cannot get bbox for $new_flop"
        return [list $new_flop "FAILED" "NO_BBOX" 0 0]
    }
    
    # Try with increasing bbox sizes
    set current_expansion $INITIAL_BBOX_EXPANSION
    
    while {$current_expansion <= $MAX_BBOX_EXPANSION} {
        puts "  Searching with bbox expansion: ${current_expansion}u"
        
        # Expand bbox
        set expanded_bbox [expand_bbox $bbox $current_expansion]
        
        # Query flops in this region
        set nearby_cells [query_flops_in_bbox $expanded_bbox]
        
        if {[sizeof_collection $nearby_cells] > 0} {
            # Convert to list of names
            set nearby_flop_names [list]
            foreach_in_collection cell $nearby_cells {
                set cell_name [get_object_name $cell]
                
                # Check if this cell is in our existing chains
                set chain [get_chain_for_flop $cell_name]
                if {$chain != ""} {
                    lappend nearby_flop_names $cell_name
                }
            }
            
            if {[llength $nearby_flop_names] > 0} {
                puts "  Found [llength $nearby_flop_names] existing chain flops in expanded bbox"
                
                # Find nearest available flop
                set result [find_nearest_available_flop $new_flop $nearby_flop_names]
                
                if {[llength $result] > 0} {
                    lassign $result closest_flop closest_chain distance
                    
                    if {$closest_flop != ""} {
                        puts "  Closest available flop: $closest_flop (chain: $closest_chain, distance: ${distance}u)"
                        
                        # Connect the flop
                        if {[connect_flop_to_chain $new_flop $closest_flop $closest_chain]} {
                            return [list $new_flop $closest_chain $closest_flop $distance "CONNECTED"]
                        } else {
                            return [list $new_flop $closest_chain $closest_flop $distance "FAILED_CONNECT"]
                        }
                    }
                }
            }
        }
        
        # Increase bbox for next iteration
        set current_expansion [expr {$current_expansion + $BBOX_INCREMENT}]
    }
    
    puts "  ERROR: No suitable chain found within maximum bbox"
    return [list $new_flop "NONE" "NONE" 0 "NO_CHAIN_FOUND"]
}

################################################################################
# Main execution
################################################################################
proc main {} {
    global scan_chain_file new_flops_file output_report
    
    puts "================================================================================"
    puts "SCAN CHAIN INSERTION - PROXIMITY-BASED FLOP INSERTION"
    puts "================================================================================"
    puts "Max chain length: $::MAX_CHAIN_LENGTH"
    puts "Scan chain file: $scan_chain_file"
    puts "New flops file: $new_flops_file"
    puts "Output report: $output_report"
    puts "================================================================================\n"
    
    # Parse scan chain file
    if {[parse_scan_chain_file $scan_chain_file] != 0} {
        puts "ERROR: Failed to parse scan chain file"
        return
    }
    
    # Read new flops
    set new_flops [read_new_flops $new_flops_file]
    if {[llength $new_flops] == 0} {
        puts "ERROR: No new flops found"
        return
    }
    
    # Open output report
    set rpt [open $output_report w]
    puts $rpt "# Scan Chain Insertion Report"
    puts $rpt "# Generated: [clock format [clock seconds]]"
    puts $rpt "#"
    puts $rpt [format "%-50s %-15s %-50s %15s %20s" "New Flop" "Chain" "Nearest Flop" "Distance (um)" "Status"]
    puts $rpt [string repeat "=" 151]
    
    # Process each new flop
    set results [list]
    set success_count 0
    set fail_count 0
    
    foreach new_flop $new_flops {
        set result [insert_new_flop $new_flop]
        lappend results $result
        
        lassign $result flop chain nearest dist status
        
        puts $rpt [format "%-50s %-15s %-50s %15.2f %20s" $flop $chain $nearest $dist $status]
        
        if {$status == "CONNECTED"} {
            incr success_count
        } else {
            incr fail_count
        }
    }
    
    # Write summary
    puts $rpt "\n"
    puts $rpt [string repeat "=" 151]
    puts $rpt "SUMMARY"
    puts $rpt [string repeat "=" 151]
    puts $rpt "Total new flops: [llength $new_flops]"
    puts $rpt "Successfully connected: $success_count"
    puts $rpt "Failed to connect: $fail_count"
    puts $rpt "\nFinal Chain Lengths:"
    puts $rpt [format "%-20s %15s" "Chain Name" "Current Length"]
    puts $rpt [string repeat "-" 37]
    
    foreach chain [lsort [array names ::chain_lengths]] {
        puts $rpt [format "%-20s %15d" $chain $::chain_lengths($chain)]
    }
    
    close $rpt
    
    puts "\n================================================================================"
    puts "INSERTION COMPLETE"
    puts "================================================================================"
    puts "Successfully connected: $success_count"
    puts "Failed: $fail_count"
    puts "Report written to: $output_report"
    puts "================================================================================\n"
}

# Run main
main
