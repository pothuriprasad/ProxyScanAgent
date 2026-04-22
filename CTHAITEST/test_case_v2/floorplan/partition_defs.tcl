# ============================================================================
# Floorplan Partition Definitions
# cpu_core_top Design
# ============================================================================

# Set die area
set_attribute -quiet [get_designs] physical_status unplaced
create_floorplan -core_utilization 0.75 -left_io2core 10 -bottom_io2core 10 -right_io2core 10 -top_io2core 10

# Define voltage areas for different domains
create_voltage_area -name VA_CORE -coordinate {100 100 900 900}
create_voltage_area -name VA_PERIPH -coordinate {100 950 900 1200}

# Create placement blockages
create_placement_blockage -bbox {200 200 300 300} -name BLK_MACRO1

# Set power domains
create_power_domain PD_CORE -elements {cpu_core_inst}
create_power_domain PD_PERIPH -elements {periph_inst}
