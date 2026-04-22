#!/usr/bin/env python3
"""Elaborate timing constraints - GENERATES CONSTRAINT ERROR"""

import datetime
import time

def log(msg, level="INFO"):
    print(f"INTEL_{level:7s}: {msg}")

def run():
    log("Elaborating timing constraints")
    log("Reading constraint file: constraints/timing_main.sdc")
    log("Reading constraint file: constraints/clock_defs.sdc")
    log("Applying clock constraint: clk_core period=400ps")
    
    # This is the key error - constraint conflict
    log("Clock constraint conflict detected. Clock 'clk_core' has multiple period definitions (400ps vs 500ps). Check constraints/clock_defs.sdc (CONSTRAINT-101)", "ERROR")
    
    timestamp = datetime.datetime.now().strftime("%a %b %d %H:%M:%S %Y")
    print(f"INTEL_INFO   : Initializing ::ivar(constraint_count) = '45' [{timestamp}]")
    print(f"INTEL_INFO   : Initializing ::ivar(clock_count) = '3' [{timestamp}]")
    
    time.sleep(0.1)
    
    log("Constraint elaboration complete with errors")
