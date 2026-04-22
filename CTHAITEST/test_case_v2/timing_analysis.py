#!/usr/bin/env python3
"""Timing analysis - generates timing violation"""

import datetime
import time

def log(msg, level="INFO"):
    print(f"INTEL_{level:7s}: {msg}")

def run():
    timestamp = datetime.datetime.now().strftime("%a %b %d %H:%M:%S %Y")
    log("Running static timing analysis")
    log("Reading timing constraints from constraints/timing_main.sdc")
    log("Reading parasitics from output/parasitic.spef")
    print(f"INTEL_INFO   : Overriding ::ivar(clock_period) = '450ps' (prev. value = '400ps') [{timestamp}]")
    print(f"INTEL_INFO   : Initializing ::ivar(worst_slack) = '-45ps' [{timestamp}]")
    
    time.sleep(0.15)
    
    # Timing error
    log("Setup timing violation detected. Path clk_core -> cpu/alu/adder has slack -45ps. See reports/timing_violations.rpt (TIMING-200)", "ERROR")
    
    log("5 hold violations detected on scan paths", "WARNING")
    log("Timing analysis complete")
