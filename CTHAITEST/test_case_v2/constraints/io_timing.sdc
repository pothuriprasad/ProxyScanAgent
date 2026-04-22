# ============================================================================
# I/O Timing Constraints
# cpu_core_top Design
# ============================================================================

# Input port delays relative to clk_core
set_input_delay -clock clk_core -max 80 [get_ports data_in*]
set_input_delay -clock clk_core -min 30 [get_ports data_in*]

# Output port delays relative to clk_core
set_output_delay -clock clk_core -max 70 [get_ports data_out*]
set_output_delay -clock clk_core -min 25 [get_ports data_out*]

# Set max transition time
set_max_transition 0.2 [all_outputs]

# Set load capacitance
set_load 0.05 [all_outputs]
