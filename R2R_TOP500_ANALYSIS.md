# Top 500 REG2REG Timing Violation Analysis & Fix Plan

**Design:** par_base_fabric_slice_0  
**Tool:** Fusion Compiler U-2022.12-SP5 (PrimeTime SI, AWP, POCV, CRPR)  
**Scenarios:** func.max_low.ttttcmaxtttt_100.tttt (459 paths), func.max_nom.ttttcmaxtttt_100.tttt (41 paths)  
**Slack Range:** -4018ps (worst) to -996ps (best of top 500)  

---

## Executive Summary

| Metric | Value |
|--------|-------|
| Total Failing Paths in Top 500 | 500 |
| Slack < -3000ps (Critical) | 10 |
| Slack -3000 to -2000ps (Severe) | 14 |
| Slack -2000 to -1500ps (Major) | 66 |
| Slack -1500 to -1000ps (Moderate) | 405 |
| Output Port Paths | 459 (91.8%) |
| Register /d Pin Paths | 23 (4.6%) |
| Scan SI Pin Paths | 18 (3.6%) |
| Dominant Scenario | func.max_low (91.8%) |
| Dominant Required Time | 669.5938ps (83.8% of paths) |

### Design Statistics
- Leaf Cells: 788,633 | Buf/Inv: 479,461 (**60.8% buf/inv ratio — extremely high**)
- Sequential Cells: 73,676 | ICG Cells: 4,180
- DRC Violations: 9,192 nets (9,062 max_transition + 171 max_cap)

---

## Category Breakdown (Non-overlapping)

| # | Category | Paths | TNS (ps) | WNS (ps) | Avg Slack | Priority |
|---|----------|-------|----------|----------|-----------|----------|
| A | SBR/PMSB Router Output Ports | 349 | -434,443 | -1,771 | -1,245 | **P1** |
| B | Shaft Proxy CRI Outputs | 58 | -77,025 | -3,267 | -1,328 | **P2** |
| C | FIVR Output Paths | 31 | -49,517 | -4,018 | -1,597 | **P2** |
| G | Dynamic Clock Gate (dyclkgate/sbclk_ff) | 23 | -33,838 | -2,351 | -1,471 | **P3** |
| D | BGR/Throttle Register Paths | 13 | -32,489 | -3,968 | -2,499 | **P3** |
| F | Scan Chain SI Paths | 18 | -31,624 | -3,028 | -1,757 | **P4** |
| E | PCG VISA Register /d Paths | 10 | -15,322 | -2,206 | -1,532 | **P4** |
| **Total** | | **500** (with minor overlaps in regex counts) | **-674,259** | **-4,018** | | |

---

## Detailed Analysis by Category

---

### CATEGORY A: SBR/PMSB Router Output Ports (349 paths, TNS=-434,443ps)
**This is your #1 priority — 70% of all failing paths and 64% of total TNS**

#### Sub-categories:
| Sub-group | Paths | Slack Range |
|-----------|-------|-------------|
| pmsbrcompute_right0 (p1-p4 fabric) | ~99 | -1,170 to -1,543ps |
| sbosbr_to_cbosbr (c2/c3 fabup) | ~86 | -1,037 to -1,330ps |
| sbrcompute0 (left1/right1 to root) | ~82 | -1,042 to -1,771ps |
| pmsbrccfroot_right (right0/right4) | ~63 | -1,032 to -1,203ps |
| sbrglobal0_to_sbrglobal1 | ~23 | -1,000 to -1,121ps |
| pmsbrglobal0_to_pmsbrglobal1 | ~11 | -998 to -1,139ps |

#### Root Cause Analysis:
1. **All 349 paths share required time = 669.5938ps** in func.max_low scenario
2. **Clock period context:** sbclk_right period = 2232ps, but output required = 669.5938ps → this means the **output delay constraint consumes ~70% of the clock period** (2232 - 669.59 = 1562.4ps of output delay)
3. **Arrival times range from 1670-1950ps** — actual logic delay is reasonable for this design complexity
4. **The constraint allows only 669.59ps for the register-to-output path** — this is extremely aggressive

#### Fixes:

**Fix A1 — Constraint Review (HIGHEST IMPACT):**
```tcl
# Check the output delay constraint on SBR ports
report_port -output [get_ports sbrcompute0_*_to_sbrcompute0_root*] -verbose
report_timing -to [get_ports sbrcompute0_right1_to_sbrcompute0_root_rep2_mpayload_rtr[0]] -path_type full -significant_digits 4

# Check what set_output_delay is applied
get_attribute [get_ports sbrcompute0_right1_to_sbrcompute0_root_rep2_mpayload_rtr[0]] max_delay
report_clock -skew [get_clocks sbclk*]
```

If the output_delay is over-constrained (likely ~1562ps), negotiate with STA/integration team to:
- Relax output_delay by 500-1000ps if interface timing allows
- Add `set_multicycle_path 2` if the receiving block samples on the next edge
- Split the path with a retiming flop near the output port

**Fix A2 — Physical Optimization (if constraints are correct):**
```tcl
# Identify buffer chains on worst SBR paths
report_timing -to [get_ports pmsbrcompute_right0_p1_fabric_tpayload[*]] -max_paths 10 -path_type full_clock_expanded
report_timing -to [get_ports sbosbr_to_cbosbr_c2_fabup_rep2_tpayload_agt[*]] -max_paths 10 -path_type full_clock_expanded

# Size up drivers near output ports
size_cell [get_cells -of_objects [get_nets -of_objects [get_ports sbrcompute0_*_rtr[*]]]] -lib_cell <largest_driver_cell>

# Remove unnecessary ECO buffers
set eco_bufs [get_cells -hierarchical *eco_hold* -filter "ref_name =~ *BUF*"]
foreach_in_collection buf $eco_bufs {
    set fanout [sizeof_collection [all_fanout -from [get_pins [get_attribute $buf full_name]/Z] -flat -endpoints_only]]
    if {$fanout == 1} { remove_buffer $buf }
}
```

**Fix A3 — Floorplan/Placement (long-term):**
- Check if SBR router output flops are placed far from output ports
- Consider adding retiming registers at partition boundaries
- Re-evaluate SBR rep2 repeater placement — these repeaters may be adding unnecessary latency

---

### CATEGORY B: Shaft Proxy CRI Outputs (58 paths, TNS=-77,025ps)

#### Key Endpoints:
| Group | Paths | Slack Range |
|-------|-------|-------------|
| shaft_proxy_base_0_m2s_left_rep6_cri_addr_s[*] | ~16 | -1,027 to -1,458ps |
| shaft_proxy_base_0_m2s_right_rep6_cri_addr_s[*] | ~12 | -1,088 to -1,180ps |
| shaft_proxy_base_0_m2s_*_rep6_cri_writedata_s[*] | ~8 | -1,075 to -1,450ps |
| shaft_proxy_base_0_crim_clkreq[__FEEDTHRU_*] | 2 | -3,260 to -3,267ps |
| shaft_proxy_base_0_shafts_idi_* | ~3 | -1,017 to -1,143ps |
| shaft_proxy_base_0_m2s_*_rep6_cri_rw_s | ~2 | -1,075 to -1,118ps |
| shaft_proxy_base_0_m2s_*_rep6_cri_addvalid_h_s | ~2 | -1,103ps |

#### Root Cause:
- **crim_clkreq paths (-3267ps):** These are feedthrough paths — signals traverse the entire partition with no local register. Required time = 942.8978ps (func.max_nom), extremely tight.
- **CRI addr/writedata paths:** Required time = 669.5938ps (same as SBR). These share the same aggressive output constraint.
- The "rep6" in the name suggests 6 levels of signal repetition — excessive buffering.

#### Fixes:

**Fix B1 — crim_clkreq Feedthrough (critical, -3267ps):**
```tcl
# Check if this is a true feedthrough or needs a false path
report_timing -through [get_ports shaft_proxy_base_0_crim_clkreq] -path_type full_clock -max_paths 1

# If truly feedthrough, add retiming flop or set false/multicycle:
set_false_path -through [get_pins shaft_proxy_base_0_crim_clkreq__FEEDTHRU_1]
# OR: Insert pipeline register
create_cell shaft_proxy_clkreq_pipe_reg <flop_cell>
```

**Fix B2 — CRI Address/Data Paths:**
```tcl
# Reduce rep6 buffer chain — 6 repetitions is excessive
report_timing -to [get_ports shaft_proxy_base_0_m2s_left_rep6_cri_addr_s[*]] -max_paths 5 -path_type full

# Look for prunable buffers
set shaft_bufs [get_cells -hier *shaft_proxy*rep6* -filter "is_combinational == true && ref_name =~ *BUF*"]
report_cell $shaft_bufs
```

---

### CATEGORY C: FIVR Output Paths (31 paths, TNS=-49,517ps)

#### Key Endpoints:
| Group | Paths | WNS | Slack Range |
|-------|-------|-----|-------------|
| fivr_ring2_unlock_out | 1 | **-4,018ps** | WNS of entire design |
| fivr_ring2_commit_rpt_slice0_idx5_q | 1 | -3,742ps | |
| fivr_ring3_commit_rpt_slice0_idx5_q | 1 | -3,420ps | |
| fivr_d2d_unlock_out | 1 | -2,190ps | |
| fivr_ifdim_usync_global_dop_* | ~6 | -1,151 to -2,502ps | |
| fivr_ring2_lba[*] | ~8 | -1,237 to -1,572ps | |
| fivr_mlc_cri_s2m_rpt_*_cri_readdata_m[*] | ~6 | -1,037 to -1,073ps | |
| fivr_d2d_to_fivr_d2d_infra_cri_s2m_rpt_*[*] | ~5 | -999 to -1,062ps | |
| fivr_mlc_cri_m2s_rpt (SI paths) | 3 | -1,579 to -2,381ps | |

#### Root Cause:
- **fivr_ring2_unlock_out (-4018ps):** Arrival = 7243ps vs Required = 3226ps. This is a **deep combinational path through the FIVR ring** — likely 30+ levels of ZINV inverters cascaded with ECO hold buffers (from prior top-5 analysis).
- **commit_rpt paths:** High arrival (5433-5756ps) indicates massive buffer chains from FIVR commit logic to output ports.
- **Required times vary:** 669.59ps (sbclk output), 2013ps (fivr-specific), 2201ps — different clock groups.

#### Fixes:

**Fix C1 — fivr_ring2_unlock_out (WNS path, -4018ps):**
```tcl
# This path had 30+ ZINV stages and ECO hold buffers from prior analysis
# Step 1: Identify all cells on the path
report_timing -to fivr_ring2_unlock_out -path_type full -significant_digits 4

# Step 2: Remove ECO hold buffers that were inserted unnecessarily on max path
set fivr_eco [get_cells -of_objects [get_timing_paths -to fivr_ring2_unlock_out] -filter "ref_name =~ *hold* || ref_name =~ *ECO*"]
# After review, selectively remove hold buffers: remove_buffer <cell>

# Step 3: Check if ZINV chain can be shortened
# This may be a FIVR analog-to-digital interface constraint issue
# Verify with FIVR IP team if unlock_out truly needs combinational path
```

**Fix C2 — FIVR Commit/LBA Paths:**
```tcl
# Check if retiming is possible for commit_rpt paths
report_timing -to [get_ports fivr_ring2_commit_rpt_slice0_idx5_q] -path_type full
report_timing -to [get_ports fivr_ring2_lba[*]] -path_type full -max_paths 3

# These likely need output delay relaxation or pipeline register insertion
```

**Fix C3 — FIVR SI Paths (fivr_mlc_cri scan):**
```tcl
# Scan chain SI violations — fix crosstalk
# Respace scan chain wires or add shielding
report_timing -to [get_pins fivr_mlc_cri_m2s_rpt_*/snps_scan*/si] -crosstalk_delta -path_type full
```

---

### CATEGORY D: BGR/Throttle Register Paths (13 paths, TNS=-32,489ps)

#### Key Endpoints:
| Group | Paths | Slack Range |
|-------|-------|-------------|
| bgr_infra_0/PD_INFRA_TAPSTATUS (DIGVIEW_OUT, FAST_THROTTLE) | 3 | -3,722 to -3,968ps |
| bgr_infra_0 metaflop2 doublesync /d | 3 | -2,727 to -3,040ps |
| bgr_base0_i_bgr_pwrdwn__FEEDTHRU | 2 | -2,893 to -2,922ps |
| bgr_infra_0_IP_Ready | 1 | -1,609ps |
| throttle_aggregator_0_o_droop/fast_throttle | 2 | -1,600 to -1,607ps |
| basetop_compute0_core_throttle__FEEDTHRU | 2 | -1,737 to -1,755ps |

#### Root Cause:
- **PD_INFRA_TAPSTATUS paths (-3968ps):** From prior top-5 analysis — 26 csi_priority_buffers + 28 throttle_naa_fix inverters + 20-25 ECO hold buffers on these input-to-register paths. This is **massive over-buffering from ECO operations**.
- **bgr_pwrdwn FEEDTHRU:** Power-down feedthrough paths with no pipeline register.
- **Required times = 1167-1178ps** (func.max_nom) — these are in the oddccfclk or default path group.

#### Fixes:

**Fix D1 — PD_INFRA_TAPSTATUS Buffer Chain Reduction:**
```tcl
# Identify and remove excessive ECO buffers on the input-to-reg path
report_timing -to [get_pins bgr_infra_0/pd_infra_inst/PD_INFRA_TAPSTATUS_RegTBnnnH_reg_DIGVIEW_OUT_0_/D] -path_type full

# Count and catalog ECO buffers
set bgr_path_cells [get_cells -of_objects [get_timing_paths -to bgr_infra_0/pd_infra_inst/PD_INFRA_TAPSTATUS*] -filter "ref_name =~ *BUF* || ref_name =~ *INV*"]
set eco_cells [filter_collection $bgr_path_cells "full_name =~ *eco* || full_name =~ *hold* || full_name =~ *naa_fix* || full_name =~ *noise*"]
echo "ECO cells to review: [sizeof_collection $eco_cells]"

# Selective removal of hold fix buffers (they help hold but hurt setup by ~40-60ps each)
# Remove 15-20 of the ECO hold buffers to recover 600-1200ps
```

**Fix D2 — CSI Priority Buffer Optimization:**
```tcl
# The 26 csi_priority_buffers are from clock-signal-integrity — verify if all 26 are needed
# Some may be redundant or can be consolidated
report_timing -through [get_cells -hier *csi_priority*] -max_paths 5 -path_type full
```

**Fix D3 — BGR FEEDTHRU & Throttle Paths:**
```tcl
# Check if feedthrough paths can be false-pathed or pipelined
# bgr_pwrdwn is likely a static power-domain signal
set_false_path -through [get_ports bgr_base0_i_bgr_pwrdwn__FEEDTHRU_*]
# OR if it's a real timing path, add a pipeline register

# Throttle paths: check if these need full-speed timing or can be multicycled
set_multicycle_path 2 -to [get_ports throttle_aggregator_0_o_*_throttle]
```

---

### CATEGORY E: PCG VISA Register Paths (10 paths, TNS=-15,322ps)

#### Key Endpoints:
- `*_pcg_visa/.../lane_in_f_reg_[3,4,6,7]_/d` — across pm_sbclk_left, pm_sbclk_right, sbclk_left, sbclk_right variants
- Slack: -1,054 to -2,206ps
- Required times: 1164-1190ps

#### Root Cause:
- PCG VISA (Post-Clock-Gate Validation and Instrumentation) mux paths
- The `lane_in_f_reg` flops capture VISA observation data
- These paths go through the PCG mux and stepdown flop stages

#### Fixes:

**Fix E1 — VISA is Debug-Only → Consider Relaxed Constraints:**
```tcl
# VISA paths are for debug/validation only, not functional
# If VISA is not used at production speed, false-path or multicycle
set_false_path -to [get_pins */pcg_visa_inst/pcg_mux/*/lane_in_f_reg_*/d]
# OR
set_multicycle_path 2 -to [get_cells -hier *pcg_visa*lane_in_f_reg*]
```

**Fix E2 — If VISA Must Time at Speed:**
```tcl
# Optimize the PCG mux path — reduce levels of logic
report_timing -to [get_pins *pcg_visa*lane_in_f_reg_3_/d] -path_type full -max_paths 3
# The mux_body/non_or_pre_gasket path has multiple mux stages — simplify
```

---

### CATEGORY F: Scan Chain SI Paths (18 paths, TNS=-31,624ps)

#### Key Endpoints:
| Group | Paths | Slack Range |
|-------|-------|-------------|
| dtf_rpt scan SI | 3 | -1,673 to -3,028ps |
| fivr_mlc_cri scan SI | 3 | -1,579 to -2,381ps |
| sbosbr scan SI | 4 | -1,572 to -1,938ps |
| dyclkgate doublesync scan SI | 1 | -1,093ps |
| Various repeater scan SI | 7 | -1,200 to -2,206ps |

#### Root Cause:
- These are **crosstalk-induced violations on scan chain SI (scan input) pins**
- SI delta values of 39-55ps show significant coupling noise
- Scan chains route through congested regions where crosstalk with functional signals is high
- The oddccfclk scan paths have tight timing (period 1072ps) making them susceptible

#### Fixes:

**Fix F1 — Scan Chain Reordering (recommended):**
```tcl
# Reorder scan chains to minimize wire length and crosstalk exposure
set_scan_configuration -chain_count <N> -clock_mixing mix_clocks
# Re-run: insert_dft ; route_opt -incremental

# Alternatively, use the scan chain rewiring flow:
# set_app_options -name route.detail.timing_driven_nets -value scan
optimize_routes -nets [get_nets -of_objects [get_pins */snps_scan*/si]]
```

**Fix F2 — Crosstalk Mitigation:**
```tcl
# Add spacing rules for scan chain SI nets
set_routing_rule scan_space_rule -spacings {M3:M8 0.100}
set_net_routing_rule [get_nets -of_objects [get_pins */snps_scan*/si]] -rule scan_space_rule

# Insert crosstalk-resistant buffers on victim SI nets
set si_pins [get_pins -hier */snps_scan*/si -filter "slack < -1000"]
# Add shielding or NDR routing for these nets
```

**Fix F3 — Scan Timing Exceptions:**
```tcl
# If scan is tested at reduced speed, relax scan timing:
set_multicycle_path 2 -to [get_pins -hier */snps_scan*/si]
# OR set scan-mode specific constraint relaxation
```

---

### CATEGORY G: Dynamic Clock Gate + SBCLK FF Paths (23 paths, TNS=-33,838ps)

#### Key Endpoints:
| Group | Paths | Slack Range |
|-------|-------|-------------|
| dyclkgate doublesync /d register | 8 | -1,000 to -1,955ps |
| dyclkgate (out) oclkack | 2 | -1,025ps |
| dyclkgate scan /si | 1 | -1,093ps |
| sbclk_*_ff4_q / ff2_q output | 12 | -1,151 to -2,351ps |

#### Root Cause:
- **sbclk ff4_q/ff2_q paths:** Required time = 149.9939ps — **extremely tight constraint!** These appear to be clock-gating enable output flops with very tight timing to the clock gate cell.
- **dyclkgate doublesync /d:** These are metastability synchronizer flops in the clock gating logic. The async-to-sync crossings are timing-constrained.
- **dyclkgate oclkack:** Clock acknowledgment output path from the dynamic clock gater.

#### Fixes:

**Fix G1 — sbclk ff4_q/ff2_q Required Time Constraint (CRITICAL CHECK):**
```tcl
# Required time = 149.99ps is suspiciously tight — check if this is correct
report_timing -from [get_cells *sbclk*ff4*] -path_type full_clock_expanded
report_clock [get_clocks -of_objects [get_cells *sbclk*ff4*]]

# If the clock period here is only ~300ps (150ps half-cycle), this may be:
# 1. A generated clock at double frequency — verify generation
# 2. An incorrect clock constraint — fix in SDC
# If constraint is correct, these cells need to be placed very close to the output pin
```

**Fix G2 — Dyclkgate Doublesync Optimization:**
```tcl
# Metastability sync flops should be placed close together
# Use dont_touch on sync cells but optimize the combo logic feeding them
set_dont_touch [get_cells -hier *doublesync*metaflop*]

# Check if the path has extra logic/buffers between sync stages
report_timing -to [get_pins *dyclkgate*doublesync*/d] -path_type full -max_paths 5
```

---

## QoR Summary: Worst Clock Groups (func.max_low scenario)

| Clock Group | WNS (ps) | TNS (ps) | Violating Paths | Action |
|-------------|----------|----------|-----------------|--------|
| **oddccfclk** | -3,028 | -133,192 | 889 | Buffer chain opt, ECO cleanup |
| **sbclk_right** | -2,578 | -45,858 | 695 | Output constraint review, driver sizing |
| **sbclk_left** | -1,247 | -18,482 | 292 | Output constraint review, driver sizing |
| **tapclk** | -588 | -69,764 | 227 | TAP chain optimization |
| tapclk_sys | -288 | -9,132 | 80 | TAP chain optimization |
| sb4tclk_right | -2,107 | -5,918 | 3 | Long combo path optimization |
| default | -2,601 | -4,707 | 9 | Case-by-case path fix |
| bscanclk | -91 | -686 | 15 | Minor — boundary scan timing |
| visaclk | -11 | -20 | 4 | Minor — almost met |
| VISA SBCLK LEFT | -18 | -18 | 1 | Minor — almost met |

**Total failing paths across all groups (max_low): ~2,215+ paths**  
**Total TNS (max_low): ~-287,777ps**

---

## Priority Action Plan

### Phase 1: Constraint Fixes (Immediate, ~60-70% TNS recovery potential)
1. **Review output_delay on SBR/PMSB ports** — Required=669.59ps vs Period=2232ps means output_delay ~1562ps. Is this correct? Even 500ps relaxation recovers 349*500 = 174,500ps TNS.
2. **Review sbclk ff4_q/ff2_q** — Required=149.99ps is likely a constraint error or misconfigured generated clock.
3. **False-path or multicycle VISA PCG paths** — 10 paths, debug-only, easy TNS recovery.
4. **False-path BGR feedthrough paths** — bgr_pwrdwn is likely static.
5. **Review shaft_proxy crim_clkreq feedthrough** — May not need at-speed timing.
6. **Multicycle-path throttle output** — If throttle response allows relaxation.
7. **Scan timing: multicycle or reduced speed** — If scan tested at slow speed.

### Phase 2: ECO Buffer Cleanup (Days, ~20-30% TNS recovery)
1. **Remove ECO hold buffers on setup-critical paths** — Especially on oddccfclk paths (bgr/throttle) which have 20-25 hold buffers adding 800-1500ps delay.
2. **Reduce csi_priority buffer chains** — 26 buffers can likely be consolidated to 8-10.
3. **Prune noise_fix/naa_fix inverter chains** — 28 inverters on throttle paths is excessive.
4. **Optimize FIVR ZINV chains** — The 30-stage cascaded inverter chain needs architectural review.

### Phase 3: Physical Optimization (Longer term, remaining violations)
1. **Driver upsizing near output ports** — Size up last-stage drivers on SBR/PMSB outputs.
2. **Scan chain reordering** — Reduce SI crosstalk violations.
3. **Repeater re-placement** — rep2/rep6 repeaters may be non-optimally placed.
4. **NDR routing** — Add spacing for crosstalk-sensitive scan nets.
5. **DRC cleanup** — 9,062 max_transition violations contribute to timing degradation.

### Phase 4: Architectural Review
1. **FIVR ring2/ring3 combinational depth** — May need architectural pipeline registers.
2. **SBR partition boundary timing** — Evaluate retiming at hierarchical boundaries.
3. **60.8% buf/inv ratio** — Investigate if this is driven by ECOs. Normal is 30-40%.

---

## Recommended Immediate Commands

```tcl
# 1. Check output delay constraints on worst SBR port
report_timing -to [get_ports sbrcompute0_right1_to_sbrcompute0_root_rep2_mpayload_rtr[0]] -path_type full_clock_expanded -significant_digits 4
get_attribute [get_ports sbrcompute0_right1_to_sbrcompute0_root_rep2_mpayload_rtr[0]] clocks -quiet
report_port [get_ports sbrcompute0_right1_to_sbrcompute0_root_rep2_mpayload_rtr[0]] -verbose

# 2. Check clock on ff4_q (149ps required)
report_timing -from [get_cells -hier *sbclk*ff4*] -path_type full_clock_expanded -max_paths 1

# 3. Count ECO buffers in design
sizeof_collection [get_cells -hier *eco* -filter "is_combinational==true"]
sizeof_collection [get_cells -hier *hold_fix* -filter "is_combinational==true"]
sizeof_collection [get_cells -hier *noise_fix* -filter "is_combinational==true"]
sizeof_collection [get_cells -hier *naa_fix* -filter "is_combinational==true"]

# 4. Check worst FIVR path
report_timing -to fivr_ring2_unlock_out -path_type full -significant_digits 4

# 5. Check DRC violations impact
report_constraint -all_violators -max_transition -nosplit > drc_max_tran.rpt
```

---
*Analysis generated from r2r_top500_summary.rpt (500 paths) and r2r_top500_qor.rpt*  
*Design: par_base_fabric_slice_0 | Timer: PrimeTime SI + AWP + POCV + CRPR*
