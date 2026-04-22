###############################################################################
# connect_flops_from_csv.tcl
#
# Synopsys Fusion Compiler ECO proc to reconnect scan-chain flops as listed
# in a two-column CSV file.
#
# CSV format  (first row is header, ignored):
#   Source Flop,Destination Flop
#   <driver_so_pin_path>,<sink_si_pin_path>
#   ...
#
# For each row the proc will:
#   1. Resolve the net currently driven by the source (so) pin.
#   2. Disconnect the sink (si) pin from its current net (always attempted).
#   3. Disconnect the source (so) pin from any net on the sink side (cleanup).
#   4. Connect the sink (si) pin to the source net.
#
# Usage:
#   source connect_flops_from_csv.tcl
#   connect_flops_from_csv /path/to/flop_connect_correction.csv
#
# Or run non-interactively:
#   fc_shell -f connect_flops_from_csv.tcl \
#            -x "connect_flops_from_csv /path/to/flop_connect_correction.csv"
###############################################################################

proc connect_flops_from_csv { csv_file } {

    if { ![file exists $csv_file] } {
        error "ERROR: CSV file not found: $csv_file"
    }

    set fp      [open $csv_file r]
    set header  1
    set total   0
    set success 0
    set failed  0
    set failed_list {}

    while { [gets $fp line] >= 0 } {

        # Skip blank lines
        if { [string trim $line] eq "" } { continue }

        # Skip header row
        if { $header } {
            set header 0
            continue
        }

        # Split on the FIRST comma only (paths themselves have no commas)
        set comma_idx [string first "," $line]
        if { $comma_idx < 0 } {
            puts "WARNING: Skipping malformed line (no comma): $line"
            continue
        }
        set driver_pin [string trim [string range $line 0 [expr {$comma_idx - 1}]]]
        set sink_pin   [string trim [string range $line [expr {$comma_idx + 1}] end]]

        incr total

        # ---- resolve objects --------------------------------------------------
        set d_pin_obj [get_pins -quiet $driver_pin]
        set s_pin_obj [get_pins -quiet $sink_pin]

        if { [sizeof_collection $d_pin_obj] == 0 } {
            puts "ERROR: Driver pin not found  -> $driver_pin"
            incr failed
            lappend failed_list $line
            continue
        }
        if { [sizeof_collection $s_pin_obj] == 0 } {
            puts "ERROR: Sink pin not found    -> $sink_pin"
            incr failed
            lappend failed_list $line
            continue
        }

        # ---- get the net driven by the source (so) pin -----------------------
        set driver_net [get_nets -of_objects $d_pin_obj]

        if { [sizeof_collection $driver_net] == 0 } {
            puts "ERROR: No net found on driver pin -> $driver_pin"
            incr failed
            lappend failed_list $line
            continue
        }

        set driver_net_name [get_attribute $driver_net full_name]

        # ---- STEP 1: disconnect all existing sinks of the driver net ---------
        # Get every pin on the driver net that is a load (sink), i.e. direction IN,
        # excluding the driver pin itself.
        set current_sinks [filter_collection \
            [get_pins -quiet -of_objects $driver_net] \
            "pin_direction == in"]
        if { [sizeof_collection $current_sinks] > 0 } {
            foreach_in_collection old_sink $current_sinks {
                set old_sink_name [get_attribute $old_sink full_name]
                if { [catch { disconnect_net $driver_net_name $old_sink } err] } {
                    puts "WARNING: Could not disconnect previous sink '$old_sink_name' from net '$driver_net_name': $err"
                } else {
                    puts "  DISCONNECTED (prev sink): $old_sink_name  <-x-  $driver_net_name"
                }
            }
        } else {
            puts "  INFO: Driver net '$driver_net_name' has no existing sink connections"
        }

        # ---- STEP 2: disconnect new sink (si) pin from its own current net ---
        set existing_sink_net [get_nets -of_objects $s_pin_obj]
        if { [sizeof_collection $existing_sink_net] > 0 } {
            set existing_sink_net_name [get_attribute $existing_sink_net full_name]
            if { [catch { disconnect_net $existing_sink_net_name $s_pin_obj } err] } {
                puts "ERROR: Failed to disconnect sink pin from net '$existing_sink_net_name': $err"
                incr failed
                lappend failed_list $line
                continue
            }
            puts "  DISCONNECTED (new sink): [get_attribute $s_pin_obj full_name]  <-x-  $existing_sink_net_name"
        } else {
            puts "  INFO: New sink pin has no existing connection -> [get_attribute $s_pin_obj full_name]"
        }

        # ---- STEP 3: connect new sink (si) pin to the driver net -------------
        if { [catch { connect_net $driver_net_name $s_pin_obj } err] } {
            puts "ERROR: Failed to connect sink pin to net '$driver_net_name': $err"
            incr failed
            lappend failed_list $line
            continue
        }

        puts "  CONNECTED  (new sink): [get_attribute $s_pin_obj full_name]  <---  $driver_net_name"
        puts "DONE pair $total: driver=[get_attribute $d_pin_obj full_name]  sink=[get_attribute $s_pin_obj full_name]"

        incr success
    }

    close $fp

    # ---- summary -------------------------------------------------------------
    puts ""
    puts "================================================================="
    puts " connect_flops_from_csv SUMMARY"
    puts "================================================================="
    puts " CSV file   : $csv_file"
    puts " Total pairs: $total"
    puts " Connected  : $success"
    puts " Failed     : $failed"
    if { $failed > 0 } {
        puts " Failed connections:"
        foreach f $failed_list {
            puts "   $f"
        }
    }
    puts "================================================================="
}

###############################################################################
# Equivalent explicit commands for the connections in
# flop_connect_correction.csv  (auto-generated reference block)
###############################################################################
#
# -- Pair 1 --
# disconnect_net [get_nets -of_objects [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/side_a_clk_rst/cg_metaflop_metaflop_2__dtfa_clk_gate_ovrd/behavioral_double_sync2/ctech_doublesync_rstb/ctech_lib_doublesync_rstb_dcszo_0_/si]] \
#               [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/side_a_clk_rst/cg_metaflop_metaflop_2__dtfa_clk_gate_ovrd/behavioral_double_sync2/ctech_doublesync_rstb/ctech_lib_doublesync_rstb_dcszo_0_/si]
# connect_net   [get_nets -of_objects [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/output_clk_rst/cg_metaflop_metaflop_2__dtfa_clk_gate_ovrd/behavioral_double_sync2/ctech_doublesync_rstb/ctech_lib_doublesync_rstb_dcszo_0_/so]] \
#               [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/side_a_clk_rst/cg_metaflop_metaflop_2__dtfa_clk_gate_ovrd/behavioral_double_sync2/ctech_doublesync_rstb/ctech_lib_doublesync_rstb_dcszo_0_/si]
#
# -- Pair 2 --
# disconnect_net [get_nets -of_objects [get_pins /dtf_rpt_base_fabric_slice_0_ccf_fabric_main_l_0_1/dtf_repeater_wrapper_inst/dtf_repeater/INTERNAL_SAMP_rst_metaflop_metaflop_2__mcr_dtf0/behavioral_double_sync2/ctech_doublesync_rstb/ctech_lib_doublesync_rstb_dcszo_0_/si]] \
#               [get_pins /dtf_rpt_base_fabric_slice_0_ccf_fabric_main_l_0_1/dtf_repeater_wrapper_inst/dtf_repeater/INTERNAL_SAMP_rst_metaflop_metaflop_2__mcr_dtf0/behavioral_double_sync2/ctech_doublesync_rstb/ctech_lib_doublesync_rstb_dcszo_0_/si]
# connect_net   [get_nets -of_objects [get_pins /dtf_rpt_base_fabric_slice_0_hbi_bl0_0/dtf_repeater_wrapper_inst/dtf_repeater/INTERNAL_SAMP_rst_metaflop_i_sync_dtfr_clk_gate_ovrd/behavioral_double_sync2/ctech_doublesync_rstb/ctech_lib_doublesync_rstb_dcszo_0_/so]] \
#               [get_pins /dtf_rpt_base_fabric_slice_0_ccf_fabric_main_l_0_1/dtf_repeater_wrapper_inst/dtf_repeater/INTERNAL_SAMP_rst_metaflop_metaflop_2__mcr_dtf0/behavioral_double_sync2/ctech_doublesync_rstb/ctech_lib_doublesync_rstb_dcszo_0_/si]
#
# -- Pair 3 --
# disconnect_net [get_nets -of_objects [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/dtf_dtf_ifc/auto_vector_MBIT_fifo_b_data_samp_reg_50__MBIT_fifo_b_data_samp_reg_49_/si]] \
#               [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/dtf_dtf_ifc/auto_vector_MBIT_fifo_b_data_samp_reg_50__MBIT_fifo_b_data_samp_reg_49_/si]
# connect_net   [get_nets -of_objects [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/dtf_dtf_ifc/auto_vector_MBIT_fifo_a_data_samp_reg_23__MBIT_fifo_a_data_samp_reg_22_/so]] \
#               [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/dtf_dtf_ifc/auto_vector_MBIT_fifo_b_data_samp_reg_50__MBIT_fifo_b_data_samp_reg_49_/si]
#
# -- Pair 4 --
# disconnect_net [get_nets -of_objects [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/dtf_dtf_ifc/auto_vector_MBIT_clk_gate_en_reg_MBIT_active_up_reg/si]] \
#               [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/dtf_dtf_ifc/auto_vector_MBIT_clk_gate_en_reg_MBIT_active_up_reg/si]
# connect_net   [get_nets -of_objects [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/dtf_dtf_ifc/ONE_DEST_uci_fsm/par_base_fabric_slice_0_tp_ctrl_reg_131/dtc_reg/so]] \
#               [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/dtf_dtf_ifc/auto_vector_MBIT_clk_gate_en_reg_MBIT_active_up_reg/si]
#
# -- Pair 5 --
# disconnect_net [get_nets -of_objects [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/side_a/auto_vector_MBIT_dtfa_upstream_sync_int_reg_MBIT_dtfa_upstream_active_out_reg/si]] \
#               [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/side_a/auto_vector_MBIT_dtfa_upstream_sync_int_reg_MBIT_dtfa_upstream_active_out_reg/si]
# connect_net   [get_nets -of_objects [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/par_base_fabric_slice_0_tp_ctrl_reg0_90/dtc_reg/so]] \
#               [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/side_a/auto_vector_MBIT_dtfa_upstream_sync_int_reg_MBIT_dtfa_upstream_active_out_reg/si]
#
# -- Pair 6 --
# disconnect_net [get_nets -of_objects [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/cg_metaflops_metaflop_mcr_cg0/behavioral_double_sync2/ctech_doublesync_rstb/ctech_lib_doublesync_rstb_dcszo_0_/si]] \
#               [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/cg_metaflops_metaflop_mcr_cg0/behavioral_double_sync2/ctech_doublesync_rstb/ctech_lib_doublesync_rstb_dcszo_0_/si]
# connect_net   [get_nets -of_objects [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/side_a_clk_rst/dtf_out_rst_b_local_sync_3_reg/so]] \
#               [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/cg_metaflops_metaflop_mcr_cg0/behavioral_double_sync2/ctech_doublesync_rstb/ctech_lib_doublesync_rstb_dcszo_0_/si]
#
# -- Pair 7 --
# disconnect_net [get_nets -of_objects [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/output_clk_rst/Close_gating_ip_reg/si]] \
#               [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/output_clk_rst/Close_gating_ip_reg/si]
# connect_net   [get_nets -of_objects [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/cg_metaflops_metaflop_mcr_cg0/behavioral_double_sync2/ctech_doublesync_rstb/ctech_lib_doublesync_rstb_dcszo_0_/so]] \
#               [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/output_clk_rst/Close_gating_ip_reg/si]
#
# -- Pair 8 --
# disconnect_net [get_nets -of_objects [get_pins /clst_ultiscan_base_fabric_slice_0/clst_ultiscan_base_fabric_slice_0_ult_scan_ctlr/i_ult_scan_edt/i_uint_retime_chaindis0/chains_si_prelat_reg_248_/si]] \
#               [get_pins /clst_ultiscan_base_fabric_slice_0/clst_ultiscan_base_fabric_slice_0_ult_scan_ctlr/i_ult_scan_edt/i_uint_retime_chaindis0/chains_si_prelat_reg_248_/si]
# connect_net   [get_nets -of_objects [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/output_clk_rst/auto_vector_MBIT_ip_rst_vec_reg_8__MBIT_ip_rst_vec_reg_7_/so]] \
#               [get_pins /clst_ultiscan_base_fabric_slice_0/clst_ultiscan_base_fabric_slice_0_ult_scan_ctlr/i_ult_scan_edt/i_uint_retime_chaindis0/chains_si_prelat_reg_248_/si]
#
# -- Pair 9 --
# disconnect_net [get_nets -of_objects [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/dtf_dtf_ifc/auto_vector_MBIT_fifo_b_data_samp_reg_23__MBIT_fifo_b_data_samp_reg_22_/si]] \
#               [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/dtf_dtf_ifc/auto_vector_MBIT_fifo_b_data_samp_reg_23__MBIT_fifo_b_data_samp_reg_22_/si]
# connect_net   [get_nets -of_objects [get_pins /clst_ultiscan_base_fabric_slice_0/clst_ultiscan_base_fabric_slice_0_ult_scan_ctlr/i_ult_scan_edt/i_uint_retime_chaindis0/edt_scan_out_reg_249_/so]] \
#               [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/dtf_dtf_ifc/auto_vector_MBIT_fifo_b_data_samp_reg_23__MBIT_fifo_b_data_samp_reg_22_/si]
#
# -- Pair 10 --
# disconnect_net [get_nets -of_objects [get_pins /clst_ultiscan_base_fabric_slice_0/clst_ultiscan_base_fabric_slice_0_ult_scan_ctlr/i_ult_scan_edt/i_uint_retime_chaindis0/chains_si_prelat_reg_249_/si]] \
#               [get_pins /clst_ultiscan_base_fabric_slice_0/clst_ultiscan_base_fabric_slice_0_ult_scan_ctlr/i_ult_scan_edt/i_uint_retime_chaindis0/chains_si_prelat_reg_249_/si]
# connect_net   [get_nets -of_objects [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/dtf_dtf_ifc/auto_vector_MBIT_dtfa_dnstream_d0_header_wd_reg_22__MBIT_dtfa_dnstream_d0_header_wd_reg_21_/so]] \
#               [get_pins /clst_ultiscan_base_fabric_slice_0/clst_ultiscan_base_fabric_slice_0_ult_scan_ctlr/i_ult_scan_edt/i_uint_retime_chaindis0/chains_si_prelat_reg_249_/si]
#
# -- Pair 11 --
# disconnect_net [get_nets -of_objects [get_pins /clst_ultiscan_base_fabric_slice_0/clst_ultiscan_base_fabric_slice_0_ult_scan_ctlr/i_ult_scan_edt/i_uint_retime_chaindis0/chains_si_prelat_reg_251_/si]] \
#               [get_pins /clst_ultiscan_base_fabric_slice_0/clst_ultiscan_base_fabric_slice_0_ult_scan_ctlr/i_ult_scan_edt/i_uint_retime_chaindis0/chains_si_prelat_reg_251_/si]
# connect_net   [get_nets -of_objects [get_pins /dtf_arb_base_fabric_slice_0_1_sb_obs1/dtf_arb_top_wrapper_inst/dtf_arb_top/side_a/GENERIC_FIFO_A_fifo_a/auto_vector_MBIT_fifo_reg_0__21__MBIT_fifo_reg_0__20_/so]] \
#               [get_pins /clst_ultiscan_base_fabric_slice_0/clst_ultiscan_base_fabric_slice_0_ult_scan_ctlr/i_ult_scan_edt/i_uint_retime_chaindis0/chains_si_prelat_reg_251_/si]
#
# -- Pair 12 --
# disconnect_net [get_nets -of_objects [get_pins /dtf_rpt_base_fabric_slice_0_ccf_fabric_main_l_0_1/dtf_repeater_wrapper_inst/dtf_repeater/auto_vector_MBIT_clk_gate_en_reg_MBIT_active_up_reg/si]] \
#               [get_pins /dtf_rpt_base_fabric_slice_0_ccf_fabric_main_l_0_1/dtf_repeater_wrapper_inst/dtf_repeater/auto_vector_MBIT_clk_gate_en_reg_MBIT_active_up_reg/si]
# connect_net   [get_nets -of_objects [get_pins /dtf_rpt_base_fabric_slice_0_hbi_bl0_1/dtf_repeater_wrapper_inst/dtf_repeater/auto_vector_MBIT_dtfr_dnstream_d0_header_out_reg_24__MBIT_dtfr_dnstream_d0_header_out_reg_23_/so]] \
#               [get_pins /dtf_rpt_base_fabric_slice_0_ccf_fabric_main_l_0_1/dtf_repeater_wrapper_inst/dtf_repeater/auto_vector_MBIT_clk_gate_en_reg_MBIT_active_up_reg/si]
#
###############################################################################
