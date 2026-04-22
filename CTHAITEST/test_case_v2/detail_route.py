#!/usr/bin/env python3
"""Detail routing - generates additional routing error"""

import datetime
import time

def log(msg, level="INFO"):
    print(f"INTEL_{level:7s}: {msg}")

def run():
    timestamp = datetime.datetime.now().strftime("%a %b %d %H:%M:%S %Y")
    log("Running detail routing")
    log("Reading routing database from output/route.db")
    print(f"INTEL_INFO   : Initializing ::ivar(route_iterations) = '5' [{timestamp}]")
    
    time.sleep(0.1)
    
    log("Detail routing complete")
    print(f"INTEL_INFO   : Overriding ::ivar(route_iterations) = '8' (prev. value = '5') [{timestamp}]")
    print(f"INTEL_INFO   : Initializing ::ivar(via_count) = '45000' [{timestamp}]")
