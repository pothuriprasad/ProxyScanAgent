#!/bin/tcsh
# Script to find the nearest flop to a given instance in Fusion Compiler
# Compatible with Fusion Compiler X-2025.06-SP2
#
# Usage: source find_nearest_flop.tcl
#        find_nearest_flop <instance_name>
#
# Example: find_nearest_flop U1234

proc find_nearest_flop {instance_name} {
    
    # Check if instance exists
    set inst_cell [get_cells -quiet $instance_name]
    if {[sizeof_collection $inst_cell] == 0} {
        puts "ERROR: Instance '$instance_name' not found in design"
        return ""
    }
    
    # Get the bounding box of the input instance
    set bbox [get_attribute $inst_cell bbox]
    if {$bbox == ""} {
        puts "ERROR: Cannot get bounding box for instance '$instance_name'"
        return ""
    }
    
    # Extract bbox coordinates: {{ll_x ll_y} {ur_x ur_y}}
    set ll_coords [lindex $bbox 0]
    set ur_coords [lindex $bbox 1]
    set ll_x [lindex $ll_coords 0]
    set ll_y [lindex $ll_coords 1]
    set ur_x [lindex $ur_coords 0]
    set ur_y [lindex $ur_coords 1]
    
    # Get instance origin for reference
    set inst_origin [get_attribute $inst_cell origin]
    set inst_x [lindex $inst_origin 0]
    set inst_y [lindex $inst_origin 1]
    
    puts "INFO: Instance '$instance_name' origin: ($inst_x, $inst_y)"
    puts "INFO: Instance bbox: ($ll_x, $ll_y) to ($ur_x, $ur_y)"
    
    # Search parameters
    set step_size 50.0 ;# 50 microns expansion step
    set max_iterations 100 ;# Maximum search iterations
    set expansion 0.0
    
    # Iterative search with expanding bbox
    for {set iter 0} {$iter < $max_iterations} {incr iter} {
        
        # Expand bbox by current expansion amount
        set search_ll_x [expr {$ll_x - $expansion}]
        set search_ll_y [expr {$ll_y - $expansion}]
        set search_ur_x [expr {$ur_x + $expansion}]
        set search_ur_y [expr {$ur_y + $expansion}]
        
        if {$iter == 0} {
            puts "INFO: Searching for flops in initial bbox..."
        } else {
            puts "INFO: Iteration $iter: Expanding search by $expansion microns..."
            puts "INFO: Search region: ($search_ll_x, $search_ll_y) to ($search_ur_x, $search_ur_y)"
        }
        
        # Query for sequential cells (flops) within the expanded bbox
        set flops [get_cells -quiet -within [list [list $search_ll_x $search_ll_y] \
                                                   [list $search_ur_x $search_ur_y]] \
                            -filter "is_sequential == true"]
        
        # Remove the input instance itself from results if it's a flop
        set flops [remove_from_collection $flops $inst_cell]
        
        set num_flops [sizeof_collection $flops]
        
        if {$num_flops > 0} {
            puts "INFO: Found $num_flops flop(s) within expanded region"
            
            # Find the nearest flop by calculating distance to each flop's origin
            set min_distance -1
            set nearest_flop ""
            set nearest_origin ""
            
            foreach_in_collection flop $flops {
                set flop_name [get_attribute $flop full_name]
                set flop_origin [get_attribute $flop origin]
                set flop_x [lindex $flop_origin 0]
                set flop_y [lindex $flop_origin 1]
                
                # Calculate Manhattan distance
                set dx [expr {abs($flop_x - $inst_x)}]
                set dy [expr {abs($flop_y - $inst_y)}]
                set distance [expr {$dx + $dy}]
                
                # Update nearest flop if this is closer
                if {$min_distance < 0 || $distance < $min_distance} {
                    set min_distance $distance
                    set nearest_flop $flop_name
                    set nearest_origin $flop_origin
                }
            }
            
            # Report results
            puts ""
            puts "========================================"
            puts "RESULT: Nearest flop found!"
            puts "========================================"
            puts "Instance:       $instance_name"
            puts "Instance origin: ($inst_x, $inst_y)"
            puts ""
            puts "Nearest flop:   $nearest_flop"
            puts "Flop origin:    $nearest_origin"
            puts "Distance:       $min_distance microns (Manhattan)"
            puts "Search radius:  $expansion microns"
            puts "Iterations:     [expr {$iter + 1}]"
            puts "========================================"
            
            return $nearest_flop
        }
        
        # Expand search region for next iteration
        set expansion [expr {$expansion + $step_size}]
    }
    
    # No flop found after max iterations
    puts ""
    puts "WARNING: No flops found within [expr {$max_iterations * $step_size}] microns of instance '$instance_name'"
    return ""
}

# Helper procedure to calculate Euclidean distance (optional alternative)
proc calculate_euclidean_distance {x1 y1 x2 y2} {
    set dx [expr {$x2 - $x1}]
    set dy [expr {$y2 - $y1}]
    return [expr {sqrt($dx*$dx + $dy*$dy)}]
}

puts "INFO: Loaded find_nearest_flop procedure"
puts "Usage: find_nearest_flop <instance_name>"
puts "Example: find_nearest_flop U1234"
