#!/usr/bin/env python3

"""
Script: check_partition_tags_timestamp.py
Purpose: Check ARWCBBA0LATEST and ARWCBBA0_CR_LATEST tags timestamp
         for finish and sta_primetime bundles across multiple partitions
"""

import os
import sys
from pathlib import Path
from datetime import datetime
import csv

# Configuration
ARC_BASE = Path("/nfs/site/disks/xne_dmrd.arc.proj_archive/arc")
OUTPUT_CSV = "/tmp/partition_tags_timestamp_report.csv"
OUTPUT_LOG = "/tmp/partition_tags_timestamp.log"

# Partition list
PARTITIONS = [
    "par_base_ccf2ccf_s01",
    "par_base_ese_cfmia",
    "par_base_ese_cse",
    "par_base_fabric_gpio",
    "par_base_fabric_sa_left",
    "par_base_fabric_sa_right",
    "par_base_fabric_shaft_misc_0",
    "par_base_fabric_shaft_misc_1",
    "par_base_fabric_slice_0",
    "par_base_fabric_slice_1",
    "par_base_fuse",
    "par_base_gip",
    "par_base_gpio_center",
    "par_base_gpio_north_l",
    "par_base_gpio_north_r",
    "par_base_gpio_south_l",
    "par_base_gpio_south_r",
    "par_base_pdn",
    "par_base_pll_farm",
    "par_base_punit",
    "par_base_santa",
    "par_base_sbo",
    "par_base_xbar_gfifo_c2u",
    "par_base_xbar_gfifo_u2c",
    "par_ccf_cbo",
    "par_ccf_fabric_h0_s0",
    "par_ccf_fabric_h0_s1",
    "par_ccf_fabric_h1_s0",
    "par_ccf_fabric_h1_s1",
    "par_ccf_fabric_main",
    "par_ccf_fivrcore_wrp",
    "par_ccf_hbi_s1",
    "par_ccf_hbi_s0",
    "par_ccf_llcdata_h1_s0",
    "par_ccf_llcdata_h0_s0",
    "par_ccf_llctag_h0",
    "par_ccf_llctag_h1",
    "par_compute_fabric",
    "par_compute_core_wrp",
    "pard2d4chnl",
    "pard2d4misc",
    "pard2d4uladda0",
    "pard2d4uladda1",
    "cbb_compute_0_physonly",
    "cbb_compute_1_physonly",
    "cbb_compute_2_physonly",
    "cbb_compute_3_physonly",
    "cbb_compute_4_physonly",
    "cbb_compute_5_physonly",
    "cbb_compute_6_physonly",
    "cbb_compute_7_physonly",
    "cbb_bottom_right_physonly",
    "par_base_td_bottom_physonly",
    "par_ccf_bottom_physonly",
    "par_base_td",
    "par_base_fivrsensevcc_wrp",
    "par_base_fivrsensevss_wrp",
    "par_base_fivrd2d_wrp",
    "par_base_fivrmlc_wrp",
    "par_base_fivrring_wrp",
    "cbb_base_ucie_physonly",
]


def get_symlink_info(path):
    """Get symlink target and modification timestamp."""
    if not path.exists():
        return None, None
    
    if path.is_symlink():
        target = os.readlink(path)
        timestamp = path.lstat().st_mtime
        return target, int(timestamp)
    return None, None


def format_timestamp(ts):
    """Convert Unix timestamp to readable datetime string."""
    if ts is None:
        return "N/A"
    return datetime.fromtimestamp(ts).strftime("%Y-%m-%d %H:%M:%S")


def check_partition(partition_name):
    """Check tags for a single partition."""
    par_base = ARC_BASE / partition_name
    
    result = {
        "partition": partition_name,
        "finish_CR_tag": "N/A",
        "finish_CR_timestamp": "N/A",
        "finish_CR_timestamp_raw": None,
        "finish_CR_datetime": "N/A",
        "finish_LATEST_tag": "N/A",
        "finish_LATEST_timestamp": "N/A",
        "finish_LATEST_timestamp_raw": None,
        "finish_LATEST_datetime": "N/A",
        "sta_CR_tag": "N/A",
        "sta_CR_timestamp": "N/A",
        "sta_CR_timestamp_raw": None,
        "sta_CR_datetime": "N/A",
        "sta_LATEST_tag": "N/A",
        "sta_LATEST_timestamp": "N/A",
        "sta_LATEST_timestamp_raw": None,
        "sta_LATEST_datetime": "N/A",
        "finish_tags_equal": "N/A",
        "sta_tags_equal": "N/A",
        "sta_LATEST_newer_than_finish_LATEST": "N/A",
        "sta_CR_newer_than_finish_CR": "N/A",
        "sta_CR_newer_than_finish_LATEST": "N/A",
        "time_diff_sta_LATEST_vs_finish_LATEST_sec": "N/A",
        "time_diff_sta_CR_vs_finish_CR_sec": "N/A",
        "time_diff_sta_CR_vs_finish_LATEST_sec": "N/A",
        "status": "OK",
        "missing_files": []
    }
    
    # Check finish/ARWCBBA0_CR_LATEST
    finish_cr_path = par_base / "finish" / "ARWCBBA0_CR_LATEST"
    tag, ts = get_symlink_info(finish_cr_path)
    if tag:
        result["finish_CR_tag"] = tag
        result["finish_CR_timestamp"] = ts
        result["finish_CR_timestamp_raw"] = ts
        result["finish_CR_datetime"] = format_timestamp(ts)
    else:
        result["missing_files"].append("finish/ARWCBBA0_CR_LATEST")
        result["status"] = "INCOMPLETE"
    
    # Check finish/ARWCBBA0LATEST
    finish_latest_path = par_base / "finish" / "ARWCBBA0LATEST"
    tag, ts = get_symlink_info(finish_latest_path)
    if tag:
        result["finish_LATEST_tag"] = tag
        result["finish_LATEST_timestamp"] = ts
        result["finish_LATEST_timestamp_raw"] = ts
        result["finish_LATEST_datetime"] = format_timestamp(ts)
    else:
        result["missing_files"].append("finish/ARWCBBA0LATEST")
        result["status"] = "INCOMPLETE"
    
    # Check sta_primetime/ARWCBBA0_CR_LATEST
    sta_cr_path = par_base / "sta_primetime" / "ARWCBBA0_CR_LATEST"
    tag, ts = get_symlink_info(sta_cr_path)
    if tag:
        result["sta_CR_tag"] = tag
        result["sta_CR_timestamp"] = ts
        result["sta_CR_timestamp_raw"] = ts
        result["sta_CR_datetime"] = format_timestamp(ts)
    else:
        result["missing_files"].append("sta_primetime/ARWCBBA0_CR_LATEST")
        result["status"] = "INCOMPLETE"
    
    # Check sta_primetime/ARWCBBA0LATEST
    sta_latest_path = par_base / "sta_primetime" / "ARWCBBA0LATEST"
    tag, ts = get_symlink_info(sta_latest_path)
    if tag:
        result["sta_LATEST_tag"] = tag
        result["sta_LATEST_timestamp"] = ts
        result["sta_LATEST_timestamp_raw"] = ts
        result["sta_LATEST_datetime"] = format_timestamp(ts)
    else:
        result["missing_files"].append("sta_primetime/ARWCBBA0LATEST")
        result["status"] = "INCOMPLETE"
    
    # Compare tags
    if result["finish_CR_tag"] != "N/A" and result["finish_LATEST_tag"] != "N/A":
        result["finish_tags_equal"] = "YES" if result["finish_CR_tag"] == result["finish_LATEST_tag"] else "NO"
    
    if result["sta_CR_tag"] != "N/A" and result["sta_LATEST_tag"] != "N/A":
        result["sta_tags_equal"] = "YES" if result["sta_CR_tag"] == result["sta_LATEST_tag"] else "NO"
    
    # Timestamp comparisons
    # Compare sta_primetime LATEST vs finish LATEST
    if result["sta_LATEST_timestamp_raw"] is not None and result["finish_LATEST_timestamp_raw"] is not None:
        time_diff = result["sta_LATEST_timestamp_raw"] - result["finish_LATEST_timestamp_raw"]
        result["time_diff_sta_LATEST_vs_finish_LATEST_sec"] = time_diff
        if time_diff > 0:
            result["sta_LATEST_newer_than_finish_LATEST"] = "YES"
        elif time_diff < 0:
            result["sta_LATEST_newer_than_finish_LATEST"] = "NO"
        else:
            result["sta_LATEST_newer_than_finish_LATEST"] = "EQUAL"
    
    # Compare sta_primetime CR_LATEST vs finish CR_LATEST
    if result["sta_CR_timestamp_raw"] is not None and result["finish_CR_timestamp_raw"] is not None:
        time_diff = result["sta_CR_timestamp_raw"] - result["finish_CR_timestamp_raw"]
        result["time_diff_sta_CR_vs_finish_CR_sec"] = time_diff
        if time_diff > 0:
            result["sta_CR_newer_than_finish_CR"] = "YES"
        elif time_diff < 0:
            result["sta_CR_newer_than_finish_CR"] = "NO"
        else:
            result["sta_CR_newer_than_finish_CR"] = "EQUAL"
    
    # Compare sta_primetime CR_LATEST vs finish LATEST
    if result["sta_CR_timestamp_raw"] is not None and result["finish_LATEST_timestamp_raw"] is not None:
        time_diff = result["sta_CR_timestamp_raw"] - result["finish_LATEST_timestamp_raw"]
        result["time_diff_sta_CR_vs_finish_LATEST_sec"] = time_diff
        if time_diff > 0:
            result["sta_CR_newer_than_finish_LATEST"] = "YES"
        elif time_diff < 0:
            result["sta_CR_newer_than_finish_LATEST"] = "NO"
        else:
            result["sta_CR_newer_than_finish_LATEST"] = "EQUAL"
    
    return result


def main():
    """Main execution function."""
    timestamp = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    
    print("=" * 80)
    print(f"Partition Tags Timestamp Checker - {timestamp}")
    print("=" * 80)
    print(f"ARC Base: {ARC_BASE}")
    print(f"Total Partitions: {len(PARTITIONS)}")
    print(f"Output CSV: {OUTPUT_CSV}")
    print(f"Output Log: {OUTPUT_LOG}")
    print("=" * 80)
    print()
    
    results = []
    log_entries = []
    
    # Process each partition
    for idx, partition in enumerate(PARTITIONS, 1):
        print(f"[{idx}/{len(PARTITIONS)}] Processing: {partition}...", end=" ")
        result = check_partition(partition)
        results.append(result)
        
        if result["status"] == "OK":
            print("✓")
        else:
            print("✗")
            log_entries.append(f"\n[{partition}] Status: {result['status']}")
            log_entries.append(f"  Missing files:")
            for mf in result["missing_files"]:
                log_entries.append(f"    - {mf}")
    
    # Write CSV report
    print(f"\nWriting CSV report to: {OUTPUT_CSV}")
    with open(OUTPUT_CSV, 'w', newline='') as csvfile:
        fieldnames = [
            "partition",
            "finish_CR_tag", "finish_CR_timestamp", "finish_CR_datetime",
            "finish_LATEST_tag", "finish_LATEST_timestamp", "finish_LATEST_datetime",
            "sta_CR_tag", "sta_CR_timestamp", "sta_CR_datetime",
            "sta_LATEST_tag", "sta_LATEST_timestamp", "sta_LATEST_datetime",
            "finish_tags_equal", "sta_tags_equal",
            "sta_LATEST_newer_than_finish_LATEST", "sta_CR_newer_than_finish_CR", "sta_CR_newer_than_finish_LATEST",
            "time_diff_sta_LATEST_vs_finish_LATEST_sec", "time_diff_sta_CR_vs_finish_CR_sec", "time_diff_sta_CR_vs_finish_LATEST_sec",
            "status"
        ]
        writer = csv.DictWriter(csvfile, fieldnames=fieldnames)
        writer.writeheader()
        
        for result in results:
            writer.writerow({
                "partition": result["partition"],
                "finish_CR_tag": result["finish_CR_tag"],
                "finish_CR_timestamp": result["finish_CR_timestamp"],
                "finish_CR_datetime": result["finish_CR_datetime"],
                "finish_LATEST_tag": result["finish_LATEST_tag"],
                "finish_LATEST_timestamp": result["finish_LATEST_timestamp"],
                "finish_LATEST_datetime": result["finish_LATEST_datetime"],
                "sta_CR_tag": result["sta_CR_tag"],
                "sta_CR_timestamp": result["sta_CR_timestamp"],
                "sta_CR_datetime": result["sta_CR_datetime"],
                "sta_LATEST_tag": result["sta_LATEST_tag"],
                "sta_LATEST_timestamp": result["sta_LATEST_timestamp"],
                "sta_LATEST_datetime": result["sta_LATEST_datetime"],
                "finish_tags_equal": result["finish_tags_equal"],
                "sta_tags_equal": result["sta_tags_equal"],
                "sta_LATEST_newer_than_finish_LATEST": result["sta_LATEST_newer_than_finish_LATEST"],
                "sta_CR_newer_than_finish_CR": result["sta_CR_newer_than_finish_CR"],
                "sta_CR_newer_than_finish_LATEST": result["sta_CR_newer_than_finish_LATEST"],
                "time_diff_sta_LATEST_vs_finish_LATEST_sec": result["time_diff_sta_LATEST_vs_finish_LATEST_sec"],
                "time_diff_sta_CR_vs_finish_CR_sec": result["time_diff_sta_CR_vs_finish_CR_sec"],
                "time_diff_sta_CR_vs_finish_LATEST_sec": result["time_diff_sta_CR_vs_finish_LATEST_sec"],
                "status": result["status"]
            })
    
    # Write log file
    print(f"Writing log file to: {OUTPUT_LOG}")
    with open(OUTPUT_LOG, 'w') as logfile:
        logfile.write(f"=== Partition Tags Timestamp Check Log - {timestamp} ===\n")
        logfile.write("\n".join(log_entries))
        if not log_entries:
            logfile.write("\nNo issues found - all partitions processed successfully!\n")
    
    # Summary
    complete = sum(1 for r in results if r["status"] == "OK")
    incomplete = sum(1 for r in results if r["status"] == "INCOMPLETE")
    
    print()
    print("=" * 80)
    print("SUMMARY")
    print("=" * 80)
    print(f"Total Partitions:     {len(results)}")
    print(f"Complete:             {complete}")
    print(f"Incomplete:           {incomplete}")
    print()
    print("To view the report:")
    print(f"  cat {OUTPUT_CSV}")
    print(f"  column -t -s, {OUTPUT_CSV} | less -S")
    print("=" * 80)
    
    return 0 if incomplete == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
