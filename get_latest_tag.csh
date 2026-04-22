#!/bin/csh

# === CONFIGURATION ===
set EMAIL_TO = "venkata.naganjaneya.prasad.pothuri@intel.com"
set EMAIL_SUBJECT = "STA vs FINISH Timestamp Comparison Report"
set CSV_FILE = "/tmp/sta_finish_report.csv"
set LOG_FILE = "/tmp/sta_finish_skipped.log"

# Clear old report and log
echo "PAR,star_pv_CR,star_pv_LATEST,STAR_PV_FLAG,sta_primetime_CR,sta_primetime_LATEST,STA_FLAG,finish_CR,finish_LATEST,FINISH_FLAG,IS_STAR_PV_GRT_FINISH,IS_STA_GRT_STAR_PV,IS_STA_GRT_FINISH" > $CSV_FILE
echo "=== Skipped PARs Log ===" > $LOG_FILE
echo "" >> $LOG_FILE

foreach par (par_base_ese_cfmia par_base_fabric_gpio par_base_fabric_shaft_misc_0 par_base_fabric_shaft_misc_1 par_base_gip par_base_gpio_north_l par_base_gpio_north_r par_base_gpio_south_l par_base_gpio_south_r par_base_pdn par_base_pll_farm par_base_xbar_gfifo_c2u par_base_xbar_gfifo_u2c par_ccf_fabric_h0_s0 par_ccf_fabric_h0_s1 par_ccf_fabric_h1_s0 par_ccf_fabric_h1_s1 par_ccf_fivrcore_wrp par_ccf_llcdata_h1_s0 par_ccf_llcdata_h0_s0 par_ccf_llctag_h0 par_ccf_llctag_h1 par_compute_core_wrp cbb_compute_0_physonly cbb_compute_1_physonly cbb_compute_2_physonly cbb_compute_3_physonly cbb_compute_4_physonly cbb_compute_5_physonly cbb_compute_6_physonly cbb_compute_7_physonly cbb_bottom_right_physonly par_base_td_bottom_physonly par_ccf_bottom_physonly par_base_td par_base_fivrsensevcc_wrp par_base_fivrsensevss_wrp par_base_fivrd2d_wrp par_base_fivrmlc_wrp par_base_fivrring_wrp cbb_base_ucie_physonly)

    set star_pv_CR = "N/A"
    set star_pv_LATEST = "N/A"
    set sta_primetime_CR = "N/A"
    set sta_primetime_LATEST = "N/A"
    set finish_CR = "N/A"
    set finish_LATEST = "N/A"
    set star_pv_CR_timeStamp = ""
    set sta_primetime_CR_timeStamp = ""
    set finish_CR_timeStamp = ""
    set skip_par = 0

    if (-e "/nfs/site/disks/xne_dmrd.arc.proj_archive/arc/$par/star_pv/ARWCBBA0_CR_LATEST") then
        set star_pv_CR = `ls -lrtd /nfs/site/disks/xne_dmrd.arc.proj_archive/arc/$par/star_pv/ARWCBBA0_CR_LATEST | tail -1 | awk '{print $11}'`
        set star_pv_CR_timeStamp = `stat -c %Y /nfs/site/disks/xne_dmrd.arc.proj_archive/arc/$par/star_pv/ARWCBBA0_CR_LATEST`
    else
        echo "[$par] Missing: star_pv/ARWCBBA0_CR_LATEST" >> $LOG_FILE
        set skip_par = 1
    endif

    if (-e "/nfs/site/disks/xne_dmrd.arc.proj_archive/arc/$par/star_pv/ARWCBBA0LATEST") then
        set star_pv_LATEST = `ls -lrtd /nfs/site/disks/xne_dmrd.arc.proj_archive/arc/$par/star_pv/ARWCBBA0LATEST | tail -1 | awk '{print $11}'`
    else
        echo "[$par] Missing: star_pv/ARWCBBA0LATEST" >> $LOG_FILE
        set skip_par = 1
    endif

    if (-e "/nfs/site/disks/xne_dmrd.arc.proj_archive/arc/$par/sta_primetime/ARWCBBA0_CR_LATEST") then
        set sta_primetime_CR = `ls -lrtd /nfs/site/disks/xne_dmrd.arc.proj_archive/arc/$par/sta_primetime/ARWCBBA0_CR_LATEST | tail -1 | awk '{print $11}'`
        set sta_primetime_CR_timeStamp = `stat -c %Y /nfs/site/disks/xne_dmrd.arc.proj_archive/arc/$par/sta_primetime/ARWCBBA0_CR_LATEST`
    else
        echo "[$par] Missing: sta_primetime/ARWCBBA0_CR_LATEST" >> $LOG_FILE
        set skip_par = 1
    endif

    if (-e "/nfs/site/disks/xne_dmrd.arc.proj_archive/arc/$par/sta_primetime/ARWCBBA0LATEST") then
        set sta_primetime_LATEST = `ls -lrtd /nfs/site/disks/xne_dmrd.arc.proj_archive/arc/$par/sta_primetime/ARWCBBA0LATEST | tail -1 | awk '{print $11}'`
    else
        echo "[$par] Missing: sta_primetime/ARWCBBA0LATEST" >> $LOG_FILE
        set skip_par = 1
    endif

    if (-e "/nfs/site/disks/xne_dmrd.arc.proj_archive/arc/$par/finish/ARWCBBA0_CR_LATEST") then
        set finish_CR = `ls -lrtd /nfs/site/disks/xne_dmrd.arc.proj_archive/arc/$par/finish/ARWCBBA0_CR_LATEST | tail -1 | awk '{print $11}'`
        set finish_CR_timeStamp = `stat -c %Y /nfs/site/disks/xne_dmrd.arc.proj_archive/arc/$par/finish/ARWCBBA0_CR_LATEST`
    else
        echo "[$par] Missing: finish/ARWCBBA0_CR_LATEST" >> $LOG_FILE
        set skip_par = 1
    endif

    if (-e "/nfs/site/disks/xne_dmrd.arc.proj_archive/arc/$par/finish/ARWCBBA0LATEST") then
        set finish_LATEST = `ls -lrtd /nfs/site/disks/xne_dmrd.arc.proj_archive/arc/$par/finish/ARWCBBA0LATEST | tail -1 | awk '{print $11}'`
    else
        echo "[$par] Missing: finish/ARWCBBA0LATEST" >> $LOG_FILE
        set skip_par = 1
    endif

    if ($skip_par == 1) then
        echo "[$par] SKIPPED - Missing required files" >> $LOG_FILE
        echo "" >> $LOG_FILE
        continue
    endif

    if ("$star_pv_CR" == "$star_pv_LATEST") then
        set STAR_PV_FLAG = EQUAL
    else
        set STAR_PV_FLAG = NONEQUAL
    endif

    if ("$sta_primetime_CR" == "$sta_primetime_LATEST") then
        set STA_FLAG = EQUAL
    else
        set STA_FLAG = NONEQUAL
    endif

    if ("$finish_CR" == "$finish_LATEST") then
        set FINISH_FLAG = EQUAL
    else
        set FINISH_FLAG = NONEQUAL
    endif

    set timestamps_valid = 1
    if ("$star_pv_CR_timeStamp" == "") then
        set timestamps_valid = 0
    endif
    if ("$finish_CR_timeStamp" == "") then
        set timestamps_valid = 0
    endif
    if ("$sta_primetime_CR_timeStamp" == "") then
        set timestamps_valid = 0
    endif

    if ($timestamps_valid == 0) then
        echo "[$par] ERROR: Empty timestamp variables, skipping arithmetic" >> $LOG_FILE
        set IS_STAR_PV_GRT_FINISH = "N/A"
        set IS_STA_GRT_STAR_PV = "N/A"
        set IS_STA_GRT_FINISH = "N/A"
    else
        @ diff = $finish_CR_timeStamp - $star_pv_CR_timeStamp
        if ($diff < 0) then
            set IS_STAR_PV_GRT_FINISH = true
        else
            set IS_STAR_PV_GRT_FINISH = false
        endif

        @ diff = $star_pv_CR_timeStamp - $sta_primetime_CR_timeStamp
        if ($diff < 0) then
            set IS_STA_GRT_STAR_PV = true
        else
            set IS_STA_GRT_STAR_PV = false
        endif

        @ diff = $finish_CR_timeStamp - $sta_primetime_CR_timeStamp
        if ($diff < 0) then
            set IS_STA_GRT_FINISH = true
        else
            set IS_STA_GRT_FINISH = false
        endif
    endif

    echo "$par,$star_pv_CR,$star_pv_LATEST,$STAR_PV_FLAG,$sta_primetime_CR,$sta_primetime_LATEST,$STA_FLAG,$finish_CR,$finish_LATEST,$FINISH_FLAG,$IS_STAR_PV_GRT_FINISH,$IS_STA_GRT_STAR_PV,$IS_STA_GRT_FINISH" >> $CSV_FILE

end

if (-s $CSV_FILE) then
    echo "Attached: STA vs FINISH timestamp comparison report." | mailx -s "$EMAIL_SUBJECT" -a "$CSV_FILE" -a "$LOG_FILE" "$EMAIL_TO"
    echo "Report emailed to $EMAIL_TO"
    echo "CSV report: $CSV_FILE"
    echo "Skipped log: $LOG_FILE"
else
    echo "No data to send."
endif
