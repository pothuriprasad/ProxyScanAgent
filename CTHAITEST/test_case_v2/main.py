#!/usr/bin/env python3
"""
Test Case v2 - Comprehensive test for MCP Debug Server v2
Tests: hierarchy, file extraction, keyword search, timing, orphan errors
"""

import datetime
import time

script_start_times = {}

def log(msg, level="INFO"):
    print(f"INTEL_{level:7s}: {msg}")

def script_start(script_name):
    timestamp = datetime.datetime.now().strftime("%a %b %d %H:%M:%S %Y")
    script_start_times[script_name] = time.time()
    print(f"INTEL_INFO   : script_start : {script_name} (type=file, level=1) [{timestamp}]")

def script_stop(script_name):
    timestamp = datetime.datetime.now().strftime("%a %b %d %H:%M:%S %Y")
    elapsed = int(time.time() - script_start_times.get(script_name, time.time()))
    print(f"INTEL_INFO   : script_stop  : {script_name} (type=file, level=1, time={elapsed} seconds) [{timestamp}]")

def main():
    timestamp = datetime.datetime.now().strftime("%a %b %d %H:%M:%S %Y")
    log("Starting VLSI Design Flow", "INFO")
    print(f"INTEL_INFO   : Initializing ::ivar(flow_script) = '/nfs/site/disks/ddi_zsc10_ind_dev01/akshatku/log_analyzer_test_logs/test_case_v2/main.py' [{timestamp}]")
    print(f"INTEL_INFO   : Initializing ::ivar(design_name) = 'cpu_core_top' [{timestamp}]")
    print(f"INTEL_INFO   : Initializing ::ivar(target_freq) = '2.5GHz' [{timestamp}]")
    
    # Phase 1: Setup and library compilation
    script_start("/nfs/site/disks/ddi_zsc10_ind_dev01/akshatku/log_analyzer_test_logs/test_case_v2/setup.py")
    import setup
    setup.run()
    script_stop("/nfs/site/disks/ddi_zsc10_ind_dev01/akshatku/log_analyzer_test_logs/test_case_v2/setup.py")
    
    # Phase 2: Design synthesis (has multiple errors)
    script_start("/nfs/site/disks/ddi_zsc10_ind_dev01/akshatku/log_analyzer_test_logs/test_case_v2/synthesis.py")
    import synthesis
    synthesis.run()
    script_stop("/nfs/site/disks/ddi_zsc10_ind_dev01/akshatku/log_analyzer_test_logs/test_case_v2/synthesis.py")
    
    # Phase 3: Place and route
    script_start("/nfs/site/disks/ddi_zsc10_ind_dev01/akshatku/log_analyzer_test_logs/test_case_v2/place_route.py")
    import place_route
    place_route.run()
    script_stop("/nfs/site/disks/ddi_zsc10_ind_dev01/akshatku/log_analyzer_test_logs/test_case_v2/place_route.py")
    
    # Orphan error outside of any script
    log("Reading configuration from config/design.json")
    log("Configuration file 'config/design.json' not found. Using defaults. (ORPHAN-001)", "ERROR")
    
    # Phase 4: Verification
    script_start("/nfs/site/disks/ddi_zsc10_ind_dev01/akshatku/log_analyzer_test_logs/test_case_v2/verification.py")
    import verification
    verification.run()
    script_stop("/nfs/site/disks/ddi_zsc10_ind_dev01/akshatku/log_analyzer_test_logs/test_case_v2/verification.py")
    
    log("Flow completed with errors", "FATAL")

if __name__ == "__main__":
    main()
