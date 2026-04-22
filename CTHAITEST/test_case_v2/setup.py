#!/usr/bin/env python3
"""Setup phase - library compilation and configuration"""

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
    log("Setting up design environment")
    log("source scripts/init_env.tcl")
    log("source /proj/vlsi/libs/stdcell_hvt.lib")
    print(f"INTEL_INFO   : Initializing ::ivar(lib_path) = '/proj/vlsi/libs' [{timestamp}]")
    
    # Call sub-script for library loading
    script_start("/nfs/site/disks/ddi_zsc10_ind_dev01/akshatku/log_analyzer_test_logs/test_case_v2/load_libs.py")
    import load_libs
    load_libs.run()
    script_stop("/nfs/site/disks/ddi_zsc10_ind_dev01/akshatku/log_analyzer_test_logs/test_case_v2/load_libs.py")
    
    log("Setup complete")
