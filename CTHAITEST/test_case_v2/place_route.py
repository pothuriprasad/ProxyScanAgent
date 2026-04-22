#!/usr/bin/env python3
"""Place and route phase - has placement and routing errors"""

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
    log("Starting place and route")
    log("source floorplan/partition_defs.tcl")
    print(f"INTEL_INFO   : Initializing ::ivar(utilization) = '0.75' [{timestamp}]")
    
    # Placement phase
    script_start("/nfs/site/disks/ddi_zsc10_ind_dev01/akshatku/log_analyzer_test_logs/test_case_v2/placement.py")
    import placement
    placement.run()
    script_stop("/nfs/site/disks/ddi_zsc10_ind_dev01/akshatku/log_analyzer_test_logs/test_case_v2/placement.py")
    
    time.sleep(0.15)
    
    # Routing phase
    script_start("/nfs/site/disks/ddi_zsc10_ind_dev01/akshatku/log_analyzer_test_logs/test_case_v2/routing.py")
    import routing
    routing.run()
    script_stop("/nfs/site/disks/ddi_zsc10_ind_dev01/akshatku/log_analyzer_test_logs/test_case_v2/routing.py")
    
    log("Place and route complete")
