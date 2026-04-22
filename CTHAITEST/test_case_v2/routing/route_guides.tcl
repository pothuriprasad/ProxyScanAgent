# ============================================================================
# Routing Guide Rules
# cpu_core_top Design
# ============================================================================

# Define routing layers
set_route_layers -layers {M1 M2 M3 M4 M5 M6 M7 M8 M9}

# Set routing effort
set_app_var route_opt_effort_level high

# Enable timing-driven routing
set_app_var route_enable_timing_driven true

# Set preferred routing direction
set_preferred_routing_direction -layers {M1} -direction horizontal
set_preferred_routing_direction -layers {M2} -direction vertical
set_preferred_routing_direction -layers {M3} -direction horizontal
set_preferred_routing_direction -layers {M4} -direction vertical

# Set via stacking rules
set_app_var route_allow_via_stacking true
set_app_var route_max_via_stack_level 3

# Set routing blockages
create_route_blockage -bbox {200 200 300 300} -layers {M1 M2 M3}
