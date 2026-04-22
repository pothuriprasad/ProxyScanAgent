# ============================================================================
# Library Loading Script
# ============================================================================

proc load_technology_library {lib_file} {
    puts "Loading library: $lib_file"
    
    if {[file exists $lib_file]} {
        read_lib $lib_file
        puts "  ✓ Library loaded successfully"
    } else {
        puts "  ✗ Error: Library file not found: $lib_file"
        return -1
    }
    
    return 0
}

# Load standard cell libraries
load_technology_library "stdcell_hvt.lib"
load_technology_library "stdcell_lvt.lib"

puts "All technology libraries loaded"
