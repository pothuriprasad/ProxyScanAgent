# ============================================================================
# Verification Setup Check Script
# cpu_core_top Design
# ============================================================================

proc check_design_setup {} {
    puts "Checking design setup..."
    
    # Check if all clocks are defined
    set clocks [get_clocks *]
    if {[sizeof_collection $clocks] == 0} {
        puts "  ✗ Error: No clocks defined"
        return -1
    } else {
        puts "  ✓ Found [sizeof_collection $clocks] clock(s)"
    }
    
    # Check if timing constraints are loaded
    set constraints [get_timing_paths -max_paths 1]
    if {[sizeof_collection $constraints] == 0} {
        puts "  ✗ Error: No timing constraints found"
        return -1
    } else {
        puts "  ✓ Timing constraints loaded"
    }
    
    # Check for design rule violations
    check_design
    
    return 0
}

# Run setup checks
check_design_setup
