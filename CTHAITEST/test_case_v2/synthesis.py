#!/usr/bin/env python3
"""Synthesis phase - has constraint errors"""

import datetime
import time

script_start_times = {}

def log(msg, level="INFO"):
    print(f"INTEL_{level:7s}: {msg}")

def script_start(script_name):
    timestamp = datetime.datetime.now().strftime("%a %b %d %H:%M:%S %Y")
    script_start_times[script_name] = time.time()
    print(f"INTEL_INFO   : script_start : {script_name} (type=file, level=2) [{timestamp}]")

def script_stop(script_name):
    timestamp = datetime.datetime.now().strftime("%a %b %d %H:%M:%S %Y")
    elapsed = int(time.time() - script_start_times.get(script_name, time.time()))
    print(f"INTEL_INFO   : script_stop  : {script_name} (type=file, level=2, time={elapsed} seconds) [{timestamp}]")

def run():
    timestamp = datetime.datetime.now().strftime("%a %b %d %H:%M:%S %Y")
    log("Starting synthesis")
    log("Reading RTL from /proj/designs/cpu_core/rtl/")
    log("source constraints/timing_main.sdc")
    print(f"INTEL_INFO   : Initializing ::ivar(clock_period) = '400ps' [{timestamp}]")
    
    # Call constraint elaboration
    script_start("/nfs/site/disks/ddi_zsc10_ind_dev01/akshatku/log_analyzer_test_logs/test_case_v2/elaborate_constraints.py")
    import elaborate_constraints
    elaborate_constraints.run()
    script_stop("/nfs/site/disks/ddi_zsc10_ind_dev01/akshatku/log_analyzer_test_logs/test_case_v2/elaborate_constraints.py")
    
    time.sleep(0.2)
    
    log("Synthesis complete")
