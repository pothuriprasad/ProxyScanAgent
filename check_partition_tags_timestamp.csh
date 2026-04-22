#!/bin/csh

# ============================================================================
# Script: check_partition_tags_timestamp.csh
# Purpose: Check ARWCBBA0LATEST and ARWCBBA0_CR_LATEST tags timestamp
#          for finish and sta_primetime bundles across multiple partitions
# ============================================================================

# === CONFIGURATION ===
set ARC_BASE = "/nfs/site/disks/xne_dmrd.arc.proj_archive/arc"
set CSV_FILE = "/tmp/partition_tags_timestamp_report.csv"
set LOG_FILE = "/tmp/partition_tags_timestamp.log"
set TIMESTAMP = `date +%Y%m%d_%H%M%S`

# Clear old report and log
echo "Creating timestamp report at $TIMESTAMP"
echo "PAR,finish_CR_LATEST_tag,finish_CR_LATEST_timestamp,finish_LATEST_tag,finish_LATEST_timestamp,sta_primetime_CR_LATEST_tag,sta_primetime_CR_LATEST_timestamp,sta_primetime_LATEST_tag,sta_primetime_LATEST_timestamp,finish_CR_eq_LATEST,sta_CR_eq_LATEST,sta_LATEST_newer_than_finish_LATEST,sta_CR_newer_than_finish_CR,sta_CR_newer_than_finish_LATEST,time_diff_sta_LATEST_vs_finish_LATEST_sec,time_diff_sta_CR_vs_finish_CR_sec,time_diff_sta_CR_vs_finish_LATEST_sec,status" > $CSV_FILE
echo "=== Partition Tags Timestamp Check Log - $TIMESTAMP ===" > $LOG_FILE
echo "" >> $LOG_FILE

# === PARTITION LIST ===
set partitions = ( \
    par_base_ccf2ccf_s01 \
    par_base_ese_cfmia \
    par_base_ese_cse \
    par_base_fabric_gpio \
    par_base_fabric_sa_left \
    par_base_fabric_sa_right \
    par_base_fabric_shaft_misc_0 \
    par_base_fabric_shaft_misc_1 \
    par_base_fabric_slice_0 \
    par_base_fabric_slice_1 \
    par_base_fuse \
    par_base_gip \
    par_base_gpio_center \
    par_base_gpio_north_l \
    par_base_gpio_north_r \
    par_base_gpio_south_l \
    par_base_gpio_south_r \
    par_base_pdn \
    par_base_pll_farm \
    par_base_punit \
    par_base_santa \
    par_base_sbo \
    par_base_xbar_gfifo_c2u \
    par_base_xbar_gfifo_u2c \
    par_ccf_cbo \
    par_ccf_fabric_h0_s0 \
    par_ccf_fabric_h0_s1 \
    par_ccf_fabric_h1_s0 \
    par_ccf_fabric_h1_s1 \
    par_ccf_fabric_main \
    par_ccf_fivrcore_wrp \
    par_ccf_hbi_s1 \
    par_ccf_hbi_s0 \
    par_ccf_llcdata_h1_s0 \
    par_ccf_llcdata_h0_s0 \
    par_ccf_llctag_h0 \
    par_ccf_llctag_h1 \
    par_compute_fabric \
    par_compute_core_wrp \
    pard2d4chnl \
    pard2d4misc \
    pard2d4uladda0 \
    pard2d4uladda1 \
    cbb_compute_0_physonly \
    cbb_compute_1_physonly \
    cbb_compute_2_physonly \
    cbb_compute_3_physonly \
    cbb_compute_4_physonly \
    cbb_compute_5_physonly \
    cbb_compute_6_physonly \
    cbb_compute_7_physonly \
    cbb_bottom_right_physonly \
    par_base_td_bottom_physonly \
    par_ccf_bottom_physonly \
    par_base_td \
    par_base_fivrsensevcc_wrp \
    par_base_fivrsensevss_wrp \
    par_base_fivrd2d_wrp \
    par_base_fivrmlc_wrp \
    par_base_fivrring_wrp \
    cbb_base_ucie_physonly \
)

# === MAIN PROCESSING LOOP ===
echo "Processing ${#partitions} partitions..."
set count = 0

foreach par ($partitions)
    @ count++
    echo "[$count/${#partitions}] Processing: $par"
    
    # Initialize variables
    set finish_CR_tag = "N/A"
    set finish_CR_ts = "N/A"
    set finish_LATEST_tag = "N/A"
    set finish_LATEST_ts = "N/A"
    set sta_CR_tag = "N/A"
    set sta_CR_ts = "N/A"
    set sta_LATEST_tag = "N/A"
    set sta_LATEST_ts = "N/A"
    set status = "OK"
    set missing_files = ()
    
    # Check finish/ARWCBBA0_CR_LATEST
    set path_finish_cr = "$ARC_BASE/$par/finish/ARWCBBA0_CR_LATEST"
    if (-e "$path_finish_cr") then
        set finish_CR_tag = `ls -ld "$path_finish_cr" | awk '{print $11}'`
        set finish_CR_ts = `stat -c %Y "$path_finish_cr"`
    else
        set missing_files = ($missing_files "finish/ARWCBBA0_CR_LATEST")
        set status = "INCOMPLETE"
    endif
    
    # Check finish/ARWCBBA0LATEST
    set path_finish_latest = "$ARC_BASE/$par/finish/ARWCBBA0LATEST"
    if (-e "$path_finish_latest") then
        set finish_LATEST_tag = `ls -ld "$path_finish_latest" | awk '{print $11}'`
        set finish_LATEST_ts = `stat -c %Y "$path_finish_latest"`
    else
        set missing_files = ($missing_files "finish/ARWCBBA0LATEST")
        set status = "INCOMPLETE"
    endif
    
    # Check sta_primetime/ARWCBBA0_CR_LATEST
    set path_sta_cr = "$ARC_BASE/$par/sta_primetime/ARWCBBA0_CR_LATEST"
    if (-e "$path_sta_cr") then
        set sta_CR_tag = `ls -ld "$path_sta_cr" | awk '{print $11}'`
        set sta_CR_ts = `stat -c %Y "$path_sta_cr"`
    else
        set missing_files = ($missing_files "sta_primetime/ARWCBBA0_CR_LATEST")
        set status = "INCOMPLETE"
    endif
    
    # Check sta_primetime/ARWCBBA0LATEST
    set path_sta_latest = "$ARC_BASE/$par/sta_primetime/ARWCBBA0LATEST"
    if (-e "$path_sta_latest") then
        set sta_LATEST_tag = `ls -ld "$path_sta_latest" | awk '{print $11}'`
        set sta_LATEST_ts = `stat -c %Y "$path_sta_latest"`
    else
        set missing_files = ($missing_files "sta_primetime/ARWCBBA0LATEST")
        set status = "INCOMPLETE"
    endif
    
    # Check if CR_LATEST equals LATEST for each bundle
    set finish_eq = "N/A"
    set sta_eq = "N/A"
    
    if ("$finish_CR_tag" != "N/A" && "$finish_LATEST_tag" != "N/A") then
        if ("$finish_CR_tag" == "$finish_LATEST_tag") then
            set finish_eq = "YES"
        else
            set finish_eq = "NO"
        endif
    endif
    
    if ("$sta_CR_tag" != "N/A" && "$sta_LATEST_tag" != "N/A") then
        if ("$sta_CR_tag" == "$sta_LATEST_tag") then
            set sta_eq = "YES"
        else
            set sta_eq = "NO"
        endif
    endif
    
    # Timestamp comparisons
    set sta_LATEST_newer_finish_LATEST = "N/A"
    set sta_CR_newer_finish_CR = "N/A"
    set sta_CR_newer_finish_LATEST = "N/A"
    set time_diff_sta_LATEST_finish_LATEST = "N/A"
    set time_diff_sta_CR_finish_CR = "N/A"
    set time_diff_sta_CR_finish_LATEST = "N/A"
    
    # Compare sta_primetime LATEST vs finish LATEST
    if ("$sta_LATEST_ts" != "N/A" && "$finish_LATEST_ts" != "N/A") then
        @ diff_sta_finish_LATEST = $sta_LATEST_ts - $finish_LATEST_ts
        set time_diff_sta_LATEST_finish_LATEST = $diff_sta_finish_LATEST
        if ($diff_sta_finish_LATEST > 0) then
            set sta_LATEST_newer_finish_LATEST = "YES"
        else if ($diff_sta_finish_LATEST < 0) then
            set sta_LATEST_newer_finish_LATEST = "NO"
        else
            set sta_LATEST_newer_finish_LATEST = "EQUAL"
        endif
    endif
    
    # Compare sta_primetime CR_LATEST vs finish CR_LATEST
    if ("$sta_CR_ts" != "N/A" && "$finish_CR_ts" != "N/A") then
        @ diff_sta_finish_CR = $sta_CR_ts - $finish_CR_ts
        set time_diff_sta_CR_finish_CR = $diff_sta_finish_CR
        if ($diff_sta_finish_CR > 0) then
            set sta_CR_newer_finish_CR = "YES"
        else if ($diff_sta_finish_CR < 0) then
            set sta_CR_newer_finish_CR = "NO"
        else
            set sta_CR_newer_finish_CR = "EQUAL"
        endif
    endif
    
    # Compare sta_primetime CR_LATEST vs finish LATEST
    if ("$sta_CR_ts" != "N/A" && "$finish_LATEST_ts" != "N/A") then
        @ diff_sta_CR_finish_LATEST = $sta_CR_ts - $finish_LATEST_ts
        set time_diff_sta_CR_finish_LATEST = $diff_sta_CR_finish_LATEST
        if ($diff_sta_CR_finish_LATEST > 0) then
            set sta_CR_newer_finish_LATEST = "YES"
        else if ($diff_sta_CR_finish_LATEST < 0) then
            set sta_CR_newer_finish_LATEST = "NO"
        else
            set sta_CR_newer_finish_LATEST = "EQUAL"
        endif
    endif
    
    # Log missing files
    if ($#missing_files > 0) then
        echo "[$par] Missing files:" >> $LOG_FILE
        foreach mf ($missing_files)
            echo "    - $mf" >> $LOG_FILE
        end
        echo "" >> $LOG_FILE
    endif
    
    # Write to CSV
    echo "$par,$finish_CR_tag,$finish_CR_ts,$finish_LATEST_tag,$finish_LATEST_ts,$sta_CR_tag,$sta_CR_ts,$sta_LATEST_tag,$sta_LATEST_ts,$finish_eq,$sta_eq,$sta_LATEST_newer_finish_LATEST,$sta_CR_newer_finish_CR,$sta_CR_newer_finish_LATEST,$time_diff_sta_LATEST_finish_LATEST,$time_diff_sta_CR_finish_CR,$time_diff_sta_CR_finish_LATEST,$status" >> $CSV_FILE
end

# === SUMMARY ===
echo ""
echo "============================================"
echo "Processing Complete!"
echo "============================================"
echo "CSV Report: $CSV_FILE"
echo "Log File:   $LOG_FILE"
echo ""
echo "Summary:"
set complete = `grep -c ",OK$" $CSV_FILE`
set incomplete = `grep -c ",INCOMPLETE$" $CSV_FILE`
echo "  Complete:   $complete partitions"
echo "  Incomplete: $incomplete partitions"
echo ""
echo "To view the report:"
echo "  cat $CSV_FILE"
echo "  column -t -s, $CSV_FILE | less -S"
echo ""
