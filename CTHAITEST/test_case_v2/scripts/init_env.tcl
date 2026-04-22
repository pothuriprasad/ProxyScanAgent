# ============================================================================
# Environment Initialization Script
# ============================================================================

puts "Initializing VLSI design environment..."

# Set up library paths
set_app_var search_path "/proj/vlsi/libs"
set_app_var link_path "* stdcell_hvt.db stdcell_lvt.db"

# Set up design directories
set_app_var design_root "/proj/designs/cpu_core"
set_app_var rtl_path "${design_root}/rtl"
set_app_var constraint_path "${design_root}/constraints"

# Enable multi-threading
set_app_var enable_multithreading true
set_app_var num_threads 8

puts "Environment initialized successfully"
