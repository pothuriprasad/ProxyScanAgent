#!/bin/tcsh
# Script to dump single-bit equivalent flops in Fusion Compiler
# Compatible with Fusion Compiler X-2025.06-SP2
#
# Usage: source dump_single_bit_flops.tcl
#        dump_single_bit_flops [output_file]
#
# Example: dump_single_bit_flops single_bit_flops.rpt

proc dump_single_bit_flops {{output_file "single_bit_flops.rpt"}} {
    
    puts "INFO: Collecting single-bit flops..."
    
    # Get all single-bit sequential cells (flops)
    set single_bit_flops [get_cells -hier -filter "multibit_width == 1 && is_sequential == true"]
    set num_single_bit [sizeof_collection $single_bit_flops]
    
    # Get all multi-bit sequential cells for comparison
    set multi_bit_flops [get_cells -hier -filter "multibit_width > 1 && is_sequential == true"]
    set num_multi_bit [sizeof_collection $multi_bit_flops]
    
    puts "INFO: Found $num_single_bit single-bit flops"
    puts "INFO: Found $num_multi_bit multi-bit flops"
    
    # Open output file
    set out_fh [open $output_file w]
    
    # Write header
    puts $out_fh "=========================================="
    puts $out_fh "SINGLE-BIT FLOP REPORT"
    puts $out_fh "=========================================="
    puts $out_fh "Generated: [date]"
    puts $out_fh ""
    puts $out_fh "Summary:"
    puts $out_fh "  Single-bit flops: $num_single_bit"
    puts $out_fh "  Multi-bit flops:  $num_multi_bit"
    puts $out_fh "  Total flops:      [expr {$num_single_bit + $num_multi_bit}]"
    puts $out_fh ""
    puts $out_fh "=========================================="
    puts $out_fh "SINGLE-BIT FLOP DETAILS"
    puts $out_fh "=========================================="
    puts $out_fh ""
    puts $out_fh [format "%-60s %-30s %-20s %-20s" "Instance Name" "Ref Name" "Origin (x, y)" "BBox"]
    puts $out_fh [string repeat "-" 130]
    
    # Iterate through single-bit flops and dump details
    set count 0
    foreach_in_collection cell $single_bit_flops {
        incr count
        
        set full_name [get_attribute $cell full_name]
        set ref_name [get_attribute $cell ref_name]
        
        # Get location information
        set origin [get_attribute -quiet $cell origin]
        if {$origin != ""} {
            set origin_str "([lindex $origin 0], [lindex $origin 1])"
        } else {
            set origin_str "N/A"
        }
        
        # Get bbox information
        set bbox [get_attribute -quiet $cell bbox]
        if {$bbox != ""} {
            set ll [lindex $bbox 0]
            set ur [lindex $bbox 1]
            set bbox_str "([lindex $ll 0], [lindex $ll 1])-([lindex $ur 0], [lindex $ur 1])"
        } else {
            set bbox_str "N/A"
        }
        
        puts $out_fh [format "%-60s %-30s %-20s %-20s" $full_name $ref_name $origin_str $bbox_str]
        
        # Progress indicator
        if {$count % 1000 == 0} {
            puts "INFO: Processed $count / $num_single_bit flops..."
        }
    }
    
    puts $out_fh ""
    puts $out_fh "=========================================="
    puts $out_fh "END OF REPORT"
    puts $out_fh "=========================================="
    
    close $out_fh
    
    puts ""
    puts "INFO: Report written to: $output_file"
    puts "INFO: Total single-bit flops dumped: $num_single_bit"
    
    return $single_bit_flops
}

# Procedure to dump single-bit flop names only (simple list)
proc dump_single_bit_flop_names {{output_file "single_bit_flop_names.txt"}} {
    
    puts "INFO: Collecting single-bit flop names..."
    
    # Get all single-bit sequential cells
    set single_bit_flops [get_cells -hier -filter "multibit_width == 1 && is_sequential == true"]
    set num_flops [sizeof_collection $single_bit_flops]
    
    puts "INFO: Found $num_flops single-bit flops"
    
    # Dump to file
    redirect -file $output_file {
        foreach_in_collection cell $single_bit_flops {
            puts [get_attribute $cell full_name]
        }
    }
    
    puts "INFO: Flop names written to: $output_file"
    
    return $single_bit_flops
}

# Procedure to dump multibit report (including single-bit equivalents)
proc dump_multibit_report {{output_file "multibit_report.rpt"}} {
    
    puts "INFO: Generating multibit report..."
    
    redirect -file $output_file {
        report_multibit
    }
    
    puts "INFO: Multibit report written to: $output_file"
    puts "INFO: This report includes banking ratio and single-bit equivalents"
}

# Procedure to get single-bit equivalents for all multibit registers
proc dump_multibit_single_bit_mapping {{output_file "multibit_to_singlebit_map.rpt"}} {
    
    puts "INFO: Collecting multibit to single-bit mapping..."
    
    # Get all multi-bit flops
    set multi_bit_flops [get_cells -hier -filter "multibit_width > 1 && is_sequential == true"]
    set num_multibit [sizeof_collection $multi_bit_flops]
    
    puts "INFO: Found $num_multibit multi-bit flops"
    
    # Open output file
    set out_fh [open $output_file w]
    
    puts $out_fh "=========================================="
    puts $out_fh "MULTI-BIT TO SINGLE-BIT EQUIVALENTS MAP"
    puts $out_fh "=========================================="
    puts $out_fh ""
    
    set count 0
    foreach_in_collection cell $multi_bit_flops {
        incr count
        
        set full_name [get_attribute $cell full_name]
        set width [get_attribute $cell multibit_width]
        set single_bit_list [get_attribute -quiet $cell single_bit_list]
        
        puts $out_fh "Multi-bit Flop: $full_name"
        puts $out_fh "  Width: $width"
        puts $out_fh "  Single-bit Equivalents:"
        
        if {$single_bit_list != ""} {
            foreach sb_cell $single_bit_list {
                puts $out_fh "    - $sb_cell"
            }
        } else {
            puts $out_fh "    - N/A (no single-bit equivalents found)"
        }
        puts $out_fh ""
        
        if {$count % 100 == 0} {
            puts "INFO: Processed $count / $num_multibit multi-bit flops..."
        }
    }
    
    close $out_fh
    
    puts "INFO: Mapping report written to: $output_file"
}

# Procedure to dump single-bit flops organized by clock domain
proc dump_single_bit_flops_by_clock {{output_file "single_bit_flops_by_clock.rpt"}} {
    
    puts "INFO: Collecting single-bit flops by clock domain..."
    
    # Get all single-bit sequential cells
    set single_bit_flops [get_cells -hier -filter "multibit_width == 1 && is_sequential == true"]
    set num_single_bit [sizeof_collection $single_bit_flops]
    
    puts "INFO: Found $num_single_bit single-bit flops"
    puts "INFO: Analyzing clock domains..."
    
    # Create associative array to group flops by clock
    array set clock_to_flops {}
    set unconstrained_flops [list]
    
    # Iterate through all single-bit flops and classify by clock
    set count 0
    foreach_in_collection cell $single_bit_flops {
        incr count
        
        set cell_name [get_attribute $cell full_name]
        
        # Get clock pin
        set clk_pins [get_pins -quiet -of_objects $cell -filter "is_clock_pin==true"]
        
        if {[sizeof_collection $clk_pins] > 0} {
            # Get clock object from the clock pin
            set clk_objs [get_clocks -quiet -of_objects $clk_pins]
            
            if {[sizeof_collection $clk_objs] > 0} {
                # Handle multiple clocks per flop (if any)
                foreach_in_collection clk_obj $clk_objs {
                    set clk_name [get_attribute $clk_obj name]
                    lappend clock_to_flops($clk_name) $cell_name
                }
            } else {
                # Clock pin exists but no clock object (unconstrained)
                lappend unconstrained_flops $cell_name
            }
        } else {
            # No clock pin found (shouldn't happen for sequential cells)
            lappend unconstrained_flops $cell_name
        }
        
        # Progress indicator
        if {$count % 1000 == 0} {
            puts "INFO: Processed $count / $num_single_bit flops..."
        }
    }
    
    # Get all clock names and sort them
    set clock_names [lsort [array names clock_to_flops]]
    set num_clocks [llength $clock_names]
    
    puts "INFO: Found $num_clocks clock domains"
    puts "INFO: Found [llength $unconstrained_flops] unconstrained flops"
    
    # Open output file and write report
    set out_fh [open $output_file w]
    
    # Write header
    puts $out_fh "=========================================="
    puts $out_fh "SINGLE-BIT FLOPS BY CLOCK DOMAIN"
    puts $out_fh "=========================================="
    puts $out_fh "Generated: [date]"
    puts $out_fh ""
    puts $out_fh "Summary:"
    puts $out_fh "  Total single-bit flops: $num_single_bit"
    puts $out_fh "  Number of clock domains: $num_clocks"
    puts $out_fh "  Unconstrained flops: [llength $unconstrained_flops]"
    puts $out_fh ""
    
    # Write clock domain breakdown
    puts $out_fh "=========================================="
    puts $out_fh "CLOCK DOMAIN BREAKDOWN"
    puts $out_fh "=========================================="
    puts $out_fh ""
    puts $out_fh [format "%-40s %10s" "Clock Domain" "Flop Count"]
    puts $out_fh [string repeat "-" 52]
    
    foreach clk_name $clock_names {
        set flop_count [llength $clock_to_flops($clk_name)]
        puts $out_fh [format "%-40s %10d" $clk_name $flop_count]
    }
    
    if {[llength $unconstrained_flops] > 0} {
        puts $out_fh [format "%-40s %10d" "UNCONSTRAINED" [llength $unconstrained_flops]]
    }
    
    puts $out_fh ""
    
    # Write detailed listings for each clock domain
    puts $out_fh "=========================================="
    puts $out_fh "DETAILED FLOP LISTINGS BY CLOCK DOMAIN"
    puts $out_fh "=========================================="
    puts $out_fh ""
    
    foreach clk_name $clock_names {
        set flops_list $clock_to_flops($clk_name)
        set flop_count [llength $flops_list]
        
        puts $out_fh "----------------------------------------"
        puts $out_fh "Clock Domain: $clk_name"
        puts $out_fh "Flop Count: $flop_count"
        puts $out_fh "----------------------------------------"
        
        foreach flop_name [lsort $flops_list] {
            puts $out_fh "  $flop_name"
        }
        
        puts $out_fh ""
    }
    
    # Write unconstrained flops if any
    if {[llength $unconstrained_flops] > 0} {
        puts $out_fh "----------------------------------------"
        puts $out_fh "UNCONSTRAINED FLOPS"
        puts $out_fh "Count: [llength $unconstrained_flops]"
        puts $out_fh "----------------------------------------"
        
        foreach flop_name [lsort $unconstrained_flops] {
            puts $out_fh "  $flop_name"
        }
        
        puts $out_fh ""
    }
    
    puts $out_fh "=========================================="
    puts $out_fh "END OF REPORT"
    puts $out_fh "=========================================="
    
    close $out_fh
    
    puts ""
    puts "INFO: Report written to: $output_file"
    puts "INFO: Clock domains found: $num_clocks"
    
    # Return summary info
    return [list $num_single_bit $num_clocks]
}

# Procedure to dump single-bit flops by clock domain (CSV format)
proc dump_single_bit_flops_by_clock_csv {{output_file "single_bit_flops_by_clock.csv"}} {
    
    puts "INFO: Collecting single-bit flops by clock domain (CSV format)..."
    
    # Get all single-bit sequential cells
    set single_bit_flops [get_cells -hier -filter "multibit_width == 1 && is_sequential == true"]
    set num_single_bit [sizeof_collection $single_bit_flops]
    
    puts "INFO: Found $num_single_bit single-bit flops"
    
    # Open CSV file
    set out_fh [open $output_file w]
    
    # Write CSV header
    puts $out_fh "Instance_Name,Ref_Name,Clock_Domain,Clock_Pin,Origin_X,Origin_Y"
    
    # Process each flop
    set count 0
    foreach_in_collection cell $single_bit_flops {
        incr count
        
        set cell_name [get_attribute $cell full_name]
        set ref_name [get_attribute $cell ref_name]
        
        # Get clock information
        set clk_pins [get_pins -quiet -of_objects $cell -filter "is_clock_pin==true"]
        
        if {[sizeof_collection $clk_pins] > 0} {
            set clk_pin_name [get_attribute [index_collection $clk_pins 0] full_name]
            set clk_objs [get_clocks -quiet -of_objects $clk_pins]
            
            if {[sizeof_collection $clk_objs] > 0} {
                set clk_name [get_attribute [index_collection $clk_objs 0] name]
            } else {
                set clk_name "UNCONSTRAINED"
            }
        } else {
            set clk_pin_name "N/A"
            set clk_name "NO_CLK_PIN"
        }
        
        # Get location
        set origin [get_attribute -quiet $cell origin]
        if {$origin != ""} {
            set origin_x [lindex $origin 0]
            set origin_y [lindex $origin 1]
        } else {
            set origin_x "N/A"
            set origin_y "N/A"
        }
        
        # Write CSV row
        puts $out_fh "$cell_name,$ref_name,$clk_name,$clk_pin_name,$origin_x,$origin_y"
        
        # Progress indicator
        if {$count % 1000 == 0} {
            puts "INFO: Processed $count / $num_single_bit flops..."
        }
    }
    
    close $out_fh
    
    puts "INFO: CSV file written to: $output_file"
}

puts "INFO: Loaded single-bit flop dump procedures"
puts ""
puts "Available commands:"
puts "  1. dump_single_bit_flops [output_file]             - Detailed report with location info"
puts "  2. dump_single_bit_flop_names [output_file]        - Simple list of flop names"
puts "  3. dump_multibit_report [output_file]              - Standard multibit report"
puts "  4. dump_multibit_single_bit_mapping [output_file]  - Map multibit to single-bit equivalents"
puts "  5. dump_single_bit_flops_by_clock [output_file]    - Group flops by clock domain"
puts "  6. dump_single_bit_flops_by_clock_csv [output_file] - Clock domain report in CSV format"
puts ""
puts "Example: dump_single_bit_flops_by_clock single_bit_flops_by_clock.rpt"
