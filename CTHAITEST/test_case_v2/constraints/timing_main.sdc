# ============================================================================
# Main Timing Constraints File
# cpu_core_top Design
# ============================================================================

# Create clock - Initial definition
create_clock -name clk_core -period 400 [get_ports clk]

# Set clock uncertainty
set_clock_uncertainty 0.05 [get_clocks clk_core]

# Set input delays
set_input_delay -clock clk_core -max 50 [all_inputs]
set_input_delay -clock clk_core -min 20 [all_inputs]

# Set output delays
set_output_delay -clock clk_core -max 50 [all_outputs]
set_output_delay -clock clk_core -min 20 [all_outputs]

# Load additional constraint files
source constraints/clock_defs.sdc
source constraints/io_timing.sdc

# Set false paths
set_false_path -from [get_ports rst_n]
