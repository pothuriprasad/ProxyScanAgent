# ============================================================================
# Placement Density Rules
# cpu_core_top Design
# ============================================================================

# Set target density
set_app_var placer_max_density 0.80

# Set placement effort
set_app_var placer_effort_level high

# Enable timing-driven placement
set_app_var placer_enable_timing_driven true

# Set placement constraints
set_placement_constraint -constraint "density 0.78" -region [get_regions CORE_REGION]

# Define high-density areas for critical paths
create_density_region -bbox {400 400 600 600} -density 0.85 -name CRITICAL_PATH_REGION

# Set spacing rules - these might conflict with tech rules
set_app_var place_opt_congestion_effort high
