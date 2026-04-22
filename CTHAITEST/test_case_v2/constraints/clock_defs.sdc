# ============================================================================
# Clock Definitions File
# cpu_core_top Design
# ============================================================================
# ROOT CAUSE: This file redefines clk_core with different period!
# ============================================================================

# Clock definitions for all domains
# Note: This conflicts with timing_main.sdc!

# Main core clock - CONFLICTING DEFINITION
# This should be 400ps to match timing_main.sdc, but is set to 500ps
# This is causing CONSTRAINT-101 error
create_clock -name clk_core -period 500 [get_ports clk]

# Peripheral clock
create_clock -name clk_periph -period 1000 [get_ports clk_periph]

# Memory interface clock
create_clock -name clk_mem -period 800 [get_ports clk_mem]

# Clock groups
set_clock_groups -asynchronous \
    -group [get_clocks clk_core] \
    -group [get_clocks clk_periph] \
    -group [get_clocks clk_mem]

# ============================================================================
# FIX: Change line 13 to use period 400 instead of 500 to resolve conflict
# create_clock -name clk_core -period 400 [get_ports clk]
# ============================================================================
