# ============================================================
# Design Statistics Collection Script
# FC / Fusion Compiler - par_base_fabric_slice_0
# Collects stats and dumps an HTML dashboard each run.
# ============================================================

set OUT_DIR  "/nfs/site/disks/zsc14.xne_rrfd.sd.004/vprasadp/GITHUB"
set RPT_FILE "$OUT_DIR/design_stats.rpt"
set HTML_FILE "$OUT_DIR/design_stats.html"

# ------------------------------------------------------------------
# Helper: safe percentage formatter
# ------------------------------------------------------------------
proc pct {num denom} {
  if {$denom == 0} { return "N/A" }
  return [format "%.1f" [expr {100.0 * $num / $denom}]]
}

# ------------------------------------------------------------------
# Helper: write one HTML table row
#   cols = list of {text ?class?}
# ------------------------------------------------------------------
proc tr_row {fh cols {row_class ""}} {
  if {$row_class ne ""} {
    puts $fh "        <tr class=\"$row_class\">"
  } else {
    puts $fh "        <tr>"
  }
  foreach col $cols {
    set txt   [lindex $col 0]
    set cls   [lindex $col 1]
    if {$cls ne ""} {
      puts $fh "          <td class=\"$cls\">$txt</td>"
    } else {
      puts $fh "          <td>$txt</td>"
    }
  }
  puts $fh "        </tr>"
}

# ==================================================================
# 1. COLLECT STATS
# ==================================================================
puts "--- Collecting cell counts ---"
set total_leaf   [sizeof_collection [get_cells -hierarchical -filter "is_hierarchical==false"]]
set seq_cells    [sizeof_collection [get_cells -hierarchical -filter "is_sequential==true"]]
set icg_cells    [sizeof_collection [get_cells -hierarchical -filter "is_integrated_clock_gating_cell==true"]]
set bufinv_cells [sizeof_collection [get_cells -hierarchical -filter "is_combinational==true && (ref_name=~*BUF* || ref_name=~*INV*)"]]
set comb_cells   [sizeof_collection [get_cells -hierarchical -filter "is_combinational==true && is_hierarchical==false"]]

puts "--- Collecting FF breakdown ---"
set total_ff  [sizeof_collection [get_cells -hierarchical -filter "is_sequential==true && is_integrated_clock_gating_cell==false"]]
set mbit_ff   [sizeof_collection [get_cells -hierarchical -filter "is_sequential==true && is_integrated_clock_gating_cell==false && lib_cell.is_multiflop==true"]]
set sbit_ff   [expr {$total_ff - $mbit_ff}]

puts "--- Collecting scan coverage ---"
set scan_ff [sizeof_collection [get_cells -of_objects [get_scan_chains]]]

puts "--- Collecting clock gating ---"
redirect -variable _cg_rpt { report_clock_gating }
# parse gated/ungated from report lines
set cg_gated_ff   0
set cg_ungated_ff 0
set cg_gated_bits 0
set cg_total_bits 0
set cg_icg_total  0
foreach line [split $_cg_rpt "\n"] {
  if {[regexp {Gated\s+Registers\s*:\s*(\d+)} $line -> v]}   { set cg_gated_ff   $v }
  if {[regexp {Ungated\s+Registers\s*:\s*(\d+)} $line -> v]} { set cg_ungated_ff $v }
  if {[regexp {Gated\s+Bits\s*:\s*(\d+)} $line -> v]}        { set cg_gated_bits $v }
  if {[regexp {Total\s+Bits\s*:\s*(\d+)} $line -> v]}        { set cg_total_bits $v }
  if {[regexp {Total\s+ICG\s+Cells\s*:\s*(\d+)} $line -> v]} { set cg_icg_total  $v }
}

puts "--- Collecting VT distribution ---"
redirect -variable _vt_rpt { report_threshold_voltage_group }
array set vt_count {}
array set vt_pct   {}
foreach line [split $_vt_rpt "\n"] {
  if {[regexp {^\s*(hpa\S+)\s+(\d+)\s+([\d.]+)%} $line -> grp cnt pp]} {
    set vt_count($grp) $cnt
    set vt_pct($grp)   $pp
  }
}

puts "--- Collecting report_design ---"
redirect -variable _rd_rpt { report_design }

# ------------------------------------------------------------------
# Write plain-text report
# ------------------------------------------------------------------
set fh [open $RPT_FILE w]
puts $fh "=== DESIGN STATS REPORT ==="
puts $fh "Generated: [clock format [clock seconds]]"
puts $fh ""
puts $fh "--- CELL COUNTS ---"
puts $fh "Total Leaf Cells     : $total_leaf"
puts $fh "Sequential Cells     : $seq_cells"
puts $fh "ICG Cells            : $icg_cells"
puts $fh "Buf/Inv Cells        : $bufinv_cells ([pct $bufinv_cells $total_leaf]%)"
puts $fh "Combinational Cells  : $comb_cells"
puts $fh ""
puts $fh "--- FLIP FLOP BREAKDOWN ---"
puts $fh "Total FF (non-ICG)   : $total_ff"
puts $fh "Single-bit FF        : $sbit_ff  ([pct $sbit_ff $total_ff]%)"
puts $fh "Multi-bit FF (MBIT)  : $mbit_ff  ([pct $mbit_ff $total_ff]%)"
puts $fh ""
puts $fh "--- SCAN COVERAGE ---"
puts $fh "Scan FF              : $scan_ff  ([pct $scan_ff $total_ff]%)"
puts $fh "Total FF (non-ICG)   : $total_ff"
puts $fh ""
puts $fh "--- CLOCK GATING ---"
puts $fh "ICG Total            : $cg_icg_total"
puts $fh "Gated FFs            : $cg_gated_ff  ([pct $cg_gated_ff [expr {$cg_gated_ff+$cg_ungated_ff}]]%)"
puts $fh "Ungated FFs          : $cg_ungated_ff"
puts $fh "Gated Bits           : $cg_gated_bits / $cg_total_bits  ([pct $cg_gated_bits $cg_total_bits]%)"
puts $fh ""
puts $fh "--- VT DISTRIBUTION ---"
foreach grp [lsort [array names vt_count]] {
  puts $fh "  $grp : $vt_count($grp)  ($vt_pct($grp)%)"
}
puts $fh ""
puts $fh "--- report_design ---"
puts $fh $_rd_rpt
close $fh
puts "Report written to: $RPT_FILE"

# ==================================================================
# 2. GENERATE HTML
# ==================================================================
# Compute derived values
set bufinv_pct  [pct $bufinv_cells $total_leaf]
set mbit_pct    [pct $mbit_ff $total_ff]
set scan_pct    [pct $scan_ff $total_ff]
set cg_inst_pct [pct $cg_gated_ff [expr {$cg_gated_ff + $cg_ungated_ff}]]
set cg_bit_pct  [pct $cg_gated_bits $cg_total_bits]

# Timestamp
set ts [clock format [clock seconds] -format "%B %d, %Y %H:%M:%S"]

set svt_cnt  [expr {[info exists vt_count(hpasvt)]   ? $vt_count(hpasvt)   : 0}]
set lvt_cnt  [expr {[info exists vt_count(hpalvt)]   ? $vt_count(hpalvt)   : 0}]
set ulvt_cnt [expr {[info exists vt_count(hpaulvt)]  ? $vt_count(hpaulvt)  : 0}]
set ulvtll_cnt [expr {[info exists vt_count(hpaulvtll)] ? $vt_count(hpaulvtll) : 0}]
set logic_vt_total [expr {$svt_cnt + $lvt_cnt + $ulvt_cnt + $ulvtll_cnt}]
set svt_lpct  [pct $svt_cnt  $logic_vt_total]
set lvt_lpct  [pct $lvt_cnt  $logic_vt_total]

# ---------- open HTML file ----------
set hf [open $HTML_FILE w]

puts $hf {<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Design Statistics — par_base_fabric_slice_0</title>
  <style>
    :root {
      --bg:#0f1117; --surface:#1a1d27; --surface2:#22263a; --border:#2e3350;
      --accent:#4f8ef7; --accent2:#7c4fff; --warn:#f7b94f; --danger:#f75f5f;
      --ok:#4fca74; --text:#d4d8f0; --text-dim:#7a80a0; --radius:10px;
    }
    *{box-sizing:border-box;margin:0;padding:0}
    body{background:var(--bg);color:var(--text);font-family:'Segoe UI',system-ui,sans-serif;font-size:14px;line-height:1.6;padding:24px 32px 48px}
    header{display:flex;align-items:center;justify-content:space-between;border-bottom:2px solid var(--border);padding-bottom:18px;margin-bottom:28px;flex-wrap:wrap;gap:12px}
    header h1{font-size:22px;font-weight:700;color:#fff} header h1 span{color:var(--accent)}
    .meta-tags{display:flex;gap:8px;flex-wrap:wrap}
    .tag{background:var(--surface2);border:1px solid var(--border);border-radius:20px;padding:3px 12px;font-size:12px;color:var(--text-dim)}
    .tag b{color:var(--text)}
    .kpi-grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(170px,1fr));gap:14px;margin-bottom:32px}
    .kpi{background:var(--surface);border:1px solid var(--border);border-radius:var(--radius);padding:16px 18px;position:relative;overflow:hidden}
    .kpi::before{content:'';position:absolute;top:0;left:0;right:0;height:3px;background:var(--kpi-color,var(--accent))}
    .kpi .label{font-size:11px;color:var(--text-dim);text-transform:uppercase;letter-spacing:.6px}
    .kpi .value{font-size:26px;font-weight:700;color:#fff;margin:4px 0 2px}
    .kpi .sub{font-size:12px;color:var(--text-dim)}
    .kpi.warn{--kpi-color:var(--warn)} .kpi.ok{--kpi-color:var(--ok)} .kpi.danger{--kpi-color:var(--danger)}
    .kpi.blue{--kpi-color:var(--accent)} .kpi.purple{--kpi-color:var(--accent2)}
    .section-grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(460px,1fr));gap:20px}
    .card{background:var(--surface);border:1px solid var(--border);border-radius:var(--radius);overflow:hidden}
    .full-card{grid-column:1/-1}
    .card-header{display:flex;align-items:center;gap:10px;background:var(--surface2);padding:12px 18px;border-bottom:1px solid var(--border)}
    .card-header .icon{width:28px;height:28px;border-radius:6px;display:flex;align-items:center;justify-content:center;font-size:14px;background:var(--card-accent,var(--accent));flex-shrink:0}
    .card-header h2{font-size:14px;font-weight:600;color:#fff}
    .card-header .note{font-size:11px;color:var(--text-dim);margin-left:auto}
    table{width:100%;border-collapse:collapse}
    thead th{background:#14172080;color:var(--text-dim);font-size:11px;font-weight:600;text-transform:uppercase;letter-spacing:.5px;padding:8px 14px;text-align:left;border-bottom:1px solid var(--border)}
    tbody td{padding:9px 14px;border-bottom:1px solid #1e2238;font-size:13px}
    tbody tr:last-child td{border-bottom:none}
    tbody tr:hover td{background:#1e243a60}
    .num{text-align:right;font-variant-numeric:tabular-nums;font-family:'Consolas',monospace}
    .pct{text-align:right;font-family:'Consolas',monospace}
    .bar-cell{width:120px}
    .bar-wrap{background:#1e2238;border-radius:4px;height:6px;overflow:hidden}
    .bar-fill{height:100%;border-radius:4px;background:var(--bar-color,var(--accent))}
    .badge{display:inline-block;padding:2px 8px;border-radius:12px;font-size:11px;font-weight:600}
    .badge.warn{background:#f7b94f22;color:var(--warn);border:1px solid #f7b94f44}
    .badge.ok{background:#4fca7422;color:var(--ok);border:1px solid #4fca7444}
    .badge.danger{background:#f75f5f22;color:var(--danger);border:1px solid #f75f5f44}
    .badge.blue{background:#4f8ef722;color:var(--accent);border:1px solid #4f8ef744}
    .badge.purple{background:#7c4fff22;color:var(--accent2);border:1px solid #7c4fff44}
    .vt-layout{display:flex;align-items:center;gap:28px;padding:18px 20px;flex-wrap:wrap}
    .donut-wrap{position:relative;width:140px;height:140px;flex-shrink:0}
    svg.donut{transform:rotate(-90deg)}
    .donut-label{position:absolute;top:50%;left:50%;transform:translate(-50%,-50%);text-align:center;pointer-events:none}
    .donut-label .big{font-size:22px;font-weight:700;color:#fff}
    .donut-label .sm{font-size:10px;color:var(--text-dim)}
    .vt-legend{flex:1;min-width:200px}
    .legend-row{display:flex;align-items:center;gap:10px;padding:5px 0;border-bottom:1px solid #1e2238}
    .legend-row:last-child{border:none}
    .legend-dot{width:10px;height:10px;border-radius:50%;flex-shrink:0}
    .legend-name{flex:1;font-size:13px}
    .legend-val{font-size:13px;font-weight:600;color:#fff;font-family:monospace}
    .legend-pct{font-size:12px;color:var(--text-dim);width:52px;text-align:right}
    .cmd-box{background:#0d0f1a;border:1px solid #2e3a55;border-radius:8px;padding:14px 18px;margin:14px 18px}
    .cmd-box code{display:block;font-family:'Consolas','Courier New',monospace;font-size:12px;color:#8ec2f5;line-height:2}
    .cmd-box code .kw{color:#c792ea} .cmd-box code .cm{color:#546e7a;font-style:italic}
    footer{margin-top:36px;padding-top:16px;border-top:1px solid var(--border);font-size:12px;color:var(--text-dim);text-align:center}
    @media(max-width:600px){body{padding:12px 14px 32px}.section-grid{grid-template-columns:1fr}}
  </style>
</head>
<body>}

# ── Header ──
puts $hf "<header>"
puts $hf "  <div>"
puts $hf "    <h1>Design Statistics &mdash; <span>par_base_fabric_slice_0</span></h1>"
puts $hf "    <p style=\"color:var(--text-dim);font-size:12px;margin-top:4px;\">Fusion Compiler U-2022.12-SP5 &nbsp;|&nbsp; Generated: $ts</p>"
puts $hf "  </div>"
puts $hf "  <div class=\"meta-tags\">"
puts $hf "    <span class=\"tag\"><b>Mode:</b> func_max_low / func_max_nom / func_max_high</span>"
puts $hf "    <span class=\"tag\"><b>Tool:</b> PrimeTime SI &middot; AWP &middot; POCV &middot; CRPR</span>"
puts $hf "  </div>"
puts $hf "</header>"

# ── KPI cards ──
puts $hf "<div class=\"kpi-grid\">"
puts $hf "  <div class=\"kpi blue\"><div class=\"label\">Standard Logic Cells</div><div class=\"value\">[format "%0.0f" [expr {$total_leaf / 1000}]]K</div><div class=\"sub\">$total_leaf leaf cells</div></div>"
puts $hf "  <div class=\"kpi blue\"><div class=\"label\">Flip Flops (Instances)</div><div class=\"value\">$total_ff</div><div class=\"sub\">non-ICG sequential</div></div>"
puts $hf "  <div class=\"kpi [expr {$cg_bit_pct >= 85 ? \"ok\" : \"warn\"}]\"><div class=\"label\">CG Coverage (bits)</div><div class=\"value\">${cg_bit_pct}%</div><div class=\"sub\">$cg_gated_bits / $cg_total_bits bits</div></div>"
puts $hf "  <div class=\"kpi purple\"><div class=\"label\">MBIT FF Instances</div><div class=\"value\">${mbit_pct}%</div><div class=\"sub\">$mbit_ff of $total_ff FFs</div></div>"
puts $hf "  <div class=\"kpi [expr {$scan_pct >= 80 ? \"ok\" : \"warn\"}]\"><div class=\"label\">Scan Coverage</div><div class=\"value\">${scan_pct}%</div><div class=\"sub\">$scan_ff / $total_ff FFs wired</div></div>"
puts $hf "  <div class=\"kpi [expr {$bufinv_pct > 50 ? \"danger\" : \"warn\"}]\"><div class=\"label\">Buf/Inv Ratio</div><div class=\"value\">${bufinv_pct}%</div><div class=\"sub\">$bufinv_cells of $total_leaf cells</div></div>"
puts $hf "  <div class=\"kpi blue\"><div class=\"label\">ICG Cells</div><div class=\"value\">$cg_icg_total</div><div class=\"sub\">clock gating cells</div></div>"
puts $hf "  <div class=\"kpi blue\"><div class=\"label\">Scan Chains</div><div class=\"value\">[sizeof_collection [get_scan_chains]]</div><div class=\"sub\">total chains</div></div>"
puts $hf "</div>"

puts $hf "<div class=\"section-grid\">"

# ── Cell Count card ──
set logic_cells [expr {$seq_cells + $comb_cells}]
set bip [pct $bufinv_cells $logic_cells]
puts $hf {  <div class="card">
    <div class="card-header" style="--card-accent:#4f8ef7">
      <div class="icon" style="background:#4f8ef7">&#9618;</div>
      <h2>Cell Count Breakdown</h2>
    </div>
    <table>
      <thead><tr><th>Category</th><th class="num">Count</th><th class="pct">%</th><th class="bar-cell">&nbsp;</th></tr></thead>
      <tbody>}
set bw [pct $bufinv_cells $total_leaf]
foreach row [list \
  [list "Sequential (FF + ICG)" $seq_cells [pct $seq_cells $total_leaf] "4fca74"] \
  [list "ICG Cells"              $icg_cells [pct $icg_cells $total_leaf] "7c4fff"] \
  [list "Buf / Inv"              $bufinv_cells [pct $bufinv_cells $total_leaf] "f75f5f"] \
  [list "Other Combinational"    [expr {$comb_cells - $bufinv_cells}] [pct [expr {$comb_cells - $bufinv_cells}] $total_leaf] "4fb8f7"] \
] {
  lassign $row label cnt pp color
  set w [expr {int($pp)}]
  set rowcls [expr {$color eq "f75f5f" ? "style=\"background:#f75f5f08\"" : ""}]
  puts $hf "        <tr $rowcls><td>$label</td><td class=\"num\">$cnt</td><td class=\"pct\">${pp}%</td>"
  puts $hf "          <td class=\"bar-cell\"><div class=\"bar-wrap\"><div class=\"bar-fill\" style=\"width:${w}%;--bar-color:#${color}\"></div></div></td></tr>"
}
puts $hf {      </tbody>
    </table>
  </div>}

# ── FF / MBIT card ──
puts $hf {  <div class="card">
    <div class="card-header" style="--card-accent:#7c4fff">
      <div class="icon" style="background:#7c4fff">&#9632;</div>
      <h2>Flip Flop &amp; Multi-bit (MBIT)</h2>
    </div>
    <table>
      <thead><tr><th>FF Type</th><th class="num">Instances</th><th class="pct">%</th></tr></thead>
      <tbody>}
puts $hf "        <tr><td><b>Total FF (non-ICG)</b></td><td class=\"num\">$total_ff</td><td class=\"pct\">100.0%</td></tr>"
puts $hf "        <tr><td>&nbsp;&nbsp;Single-bit</td><td class=\"num\">$sbit_ff</td><td class=\"pct\">[pct $sbit_ff $total_ff]%</td></tr>"
puts $hf "        <tr style=\"background:#7c4fff08\"><td>&nbsp;&nbsp;<b>Multi-bit (MBIT)</b></td><td class=\"num\">$mbit_ff</td><td class=\"pct\"><span class=\"badge purple\">${mbit_pct}%</span></td></tr>"
puts $hf {      </tbody>
    </table>
  </div>}

# ── Scan Coverage card ──
set scan_not [expr {$total_ff - $scan_ff}]
puts $hf {  <div class="card">
    <div class="card-header" style="--card-accent:#f7b94f">
      <div class="icon" style="background:#f7b94f;color:#000">&#8594;</div>
      <h2>Scan Coverage</h2>
    </div>
    <table>
      <thead><tr><th>Metric</th><th class="num">Count</th><th class="pct">%</th></tr></thead>
      <tbody>}
puts $hf "        <tr><td>Total FF (non-ICG)</td><td class=\"num\">$total_ff</td><td class=\"pct\">100.0%</td></tr>"
puts $hf "        <tr><td>FFs wired into scan chains</td><td class=\"num\">$scan_ff</td><td class=\"pct\"><span class=\"badge [expr {$scan_pct >= 80 ? \"ok\" : \"warn\"}]\">${scan_pct}%</span></td></tr>"
puts $hf "        <tr><td>FFs not yet chained</td><td class=\"num\">$scan_not</td><td class=\"pct\">[pct $scan_not $total_ff]%</td></tr>"
puts $hf {      </tbody>
    </table>
    <div style="padding:14px 14px 6px">
      <div class="bar-wrap" style="height:14px;border-radius:6px">}
set sw [expr {int($scan_pct)}]
puts $hf "        <div class=\"bar-fill\" style=\"width:${sw}%;--bar-color:#f7b94f;height:14px;border-radius:6px\"></div>"
puts $hf {      </div>
    </div>
  </div>}

# ── Clock Gating card ──
puts $hf {  <div class="card">
    <div class="card-header" style="--card-accent:#4fca74">
      <div class="icon" style="background:#4fca74;color:#000">&#9651;</div>
      <h2>Clock Gating Coverage</h2>
    </div>
    <table>
      <thead><tr><th>Metric</th><th class="num">Count</th><th class="pct">%</th></tr></thead>
      <tbody>}
puts $hf "        <tr><td>Total ICG Cells</td><td class=\"num\">$cg_icg_total</td><td class=\"pct\">&mdash;</td></tr>"
puts $hf "        <tr><td>Gated FF Instances</td><td class=\"num\">$cg_gated_ff</td><td class=\"pct\"><span class=\"badge ok\">${cg_inst_pct}%</span></td></tr>"
puts $hf "        <tr><td>Ungated FF Instances</td><td class=\"num\">$cg_ungated_ff</td><td class=\"pct\">[pct $cg_ungated_ff [expr {$cg_gated_ff+$cg_ungated_ff}]]%</td></tr>"
puts $hf "        <tr><td>Gated Equiv. Bits</td><td class=\"num\">$cg_gated_bits</td><td class=\"pct\"><span class=\"badge ok\">${cg_bit_pct}%</span></td></tr>"
puts $hf "        <tr><td>Total Equiv. Bits</td><td class=\"num\">$cg_total_bits</td><td class=\"pct\">&mdash;</td></tr>"
set ug_bits [expr {$cg_total_bits - $cg_gated_bits}]
puts $hf "        <tr><td>Ungated Equiv. Bits</td><td class=\"num\">$ug_bits</td><td class=\"pct\">[pct $ug_bits $cg_total_bits]%</td></tr>"
puts $hf {      </tbody>
    </table>
    <div style="padding:12px 14px 14px">
      <div style="display:flex;gap:5px">}
if {$cg_total_bits > 0} {
  set gw [expr {int(111.0 * $cg_gated_bits / $cg_total_bits)}]
  set uw [expr {111 - $gw}]
} else {
  set gw 0; set uw 111
}
puts $hf "        <div style=\"flex:$gw;background:#4fca74;height:12px;border-radius:6px 0 0 6px\"></div>"
puts $hf "        <div style=\"flex:$uw;background:#f7b94f;height:12px;border-radius:0 6px 6px 0\"></div>"
puts $hf {      </div>
      <div style="display:flex;justify-content:space-between;font-size:11px;color:var(--text-dim);margin-top:5px">
        <span style="color:#4fca74">&#9632; Gated</span>
        <span style="color:#f7b94f">&#9632; Ungated</span>
      </div>
    </div>
  </div>}

# ── VT Distribution card ──
puts $hf {  <div class="card full-card">
    <div class="card-header" style="--card-accent:#f75f5f">
      <div class="icon" style="background:#f75f5f">V</div>
      <h2>Threshold Voltage (VT) Distribution</h2>
      <span class="note">Standard logic cells — excl. macros &amp; physical-only</span>
    </div>
    <div class="vt-layout">
      <div class="donut-wrap">
        <svg class="donut" width="140" height="140" viewBox="0 0 140 140">}
# Build donut segments
set circ [expr {2 * 3.14159265 * 54}]
set offset 0
set vt_colors {hpasvt #4f8ef7 hpalvt #f7b94f hpaulvtll #f75f5f hpaulvt #a07cff}
foreach {grp color} $vt_colors {
  set cnt [expr {[info exists vt_count($grp)] ? $vt_count($grp) : 0}]
  if {$logic_vt_total > 0} {
    set arc [format "%.2f" [expr {$circ * $cnt / $logic_vt_total}]]
    set gap [format "%.2f" [expr {$circ - $arc}]]
  } else { set arc 0; set gap $circ }
  puts $hf "          <circle cx=\"70\" cy=\"70\" r=\"54\" fill=\"none\" stroke=\"$color\" stroke-width=\"22\" stroke-dasharray=\"$arc $gap\" stroke-dashoffset=\"-$offset\"/>"
  if {$logic_vt_total > 0} { set offset [expr {$offset + $circ * $cnt / $logic_vt_total}] }
}
puts $hf {        </svg>
        <div class="donut-label"><div class="big">VT</div><div class="sm">distribution</div></div>
      </div>
      <div class="vt-legend">}
foreach {grp color} $vt_colors {
  set cnt [expr {[info exists vt_count($grp)] ? $vt_count($grp) : 0}]
  set pp  [pct $cnt $logic_vt_total]
  puts $hf "        <div class=\"legend-row\"><div class=\"legend-dot\" style=\"background:$color\"></div>"
  puts $hf "          <div class=\"legend-name\">$grp</div>"
  puts $hf "          <div class=\"legend-val\">$cnt</div>"
  puts $hf "          <div class=\"legend-pct\">${pp}%</div></div>"
}
puts $hf {      </div>
      <div style="flex:1;min-width:300px">
        <table>
          <thead><tr><th>VT Group</th><th class="num">Cell Count</th><th class="pct">% (of logic)</th></tr></thead>
          <tbody>}
foreach {grp color} $vt_colors {
  set cnt [expr {[info exists vt_count($grp)] ? $vt_count($grp) : 0}]
  set pp  [pct $cnt $logic_vt_total]
  puts $hf "            <tr><td><span style=\"color:$color\">&#9632;</span> $grp</td><td class=\"num\">$cnt</td><td class=\"pct\">${pp}%</td></tr>"
}
puts $hf {          </tbody>
        </table>
      </div>
    </div>
  </div>}

# ── Quick commands card ──
puts $hf {  <div class="card full-card">
    <div class="card-header" style="--card-accent:#546e7a">
      <div class="icon" style="background:#546e7a">&gt;_</div>
      <h2>Quick Re-Query Commands (fc_shell / Tcl)</h2>
    </div>
    <div class="cmd-box">
      <code><span class="kw">report_design</span>                                        <span class="cm">;# Cell counts, MBIT, scan chain count</span></code>
      <code><span class="kw">report_clock_gating</span>                                  <span class="cm">;# CG coverage + multibit breakdown</span></code>
      <code><span class="kw">report_threshold_voltage_group</span>                       <span class="cm">;# VT distribution</span></code>
      <code><span class="kw">report_scan_chain</span>                                    <span class="cm">;# All scan chain names + available bits</span></code>
      <code><span class="kw">sizeof_collection</span> [get_cells -of_objects [get_scan_chains]]          <span class="cm">;# scan-wired FF count</span></code>
    </div>
  </div>}

puts $hf "</div>"

# ── Footer ──
puts $hf "<footer>"
puts $hf "  Design: par_base_fabric_slice_0 &nbsp;|&nbsp; Fusion Compiler U-2022.12-SP5 &nbsp;|&nbsp; $ts"
puts $hf "</footer>"
puts $hf "</body>"
puts $hf "</html>"

close $hf
puts "HTML dashboard written to: $HTML_FILE"
