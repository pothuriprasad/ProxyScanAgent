#!/usr/bin/env python3
"""Routing - ALSO GENERATES DRC ERROR (to test script selection)"""

import datetime
import time

script_start_times = {}

def log(msg, level="INFO"):
    print(f"INTEL_{level:7s}: {msg}")

def script_start(script_name):
    timestamp = datetime.datetime.now().strftime("%a %b %d %H:%M:%S %Y")
    script_start_times[script_name] = time.time()
    print(f"INTEL_INFO   : script_start : {script_name} (type=file, level=3) [{timestamp}]")

def script_stop(script_name):
    timestamp = datetime.datetime.now().strftime("%a %b %d %H:%M:%S %Y")
    elapsed = int(time.time() - script_start_times.get(script_name, time.time()))
    print(f"INTEL_INFO   : script_stop  : {script_name} (type=file, level=3, time={elapsed} seconds) [{timestamp}]")

def run():
    timestamp = datetime.datetime.now().strftime("%a %b %d %H:%M:%S %Y")
    log("Running global routing")
    log("source routing/route_guides.tcl")
    print(f"INTEL_INFO   : Initializing ::ivar(route_layers) = 'M1-M9' [{timestamp}]")
    
    time.sleep(0.18)
    
    # Call detail routing
    script_start("/nfs/site/disks/ddi_zsc10_ind_dev01/akshatku/log_analyzer_test_logs/test_case_v2/detail_route.py")
    import detail_route
    detail_route.run()
    script_stop("/nfs/site/disks/ddi_zsc10_ind_dev01/akshatku/log_analyzer_test_logs/test_case_v2/detail_route.py")
    
    # Same DRC error as placement (to test script selection)
    log("Design rule violation detected. Minimum spacing violated for layer M3. Check design rules in tech/drc_rules.txt (DRC-045)", "ERROR")
    
    log("12 routing vias exceed current density limits", "WARNING")
    log("Routing complete with errors")
