# Error/Warning Chain Analysis for test_case_v2

This document shows how each error and warning in `test.log` chains through collateral files when investigated using `build_context_rich_query()` + helper tools.

---

## ERROR 1: CONSTRAINT-101 (Clock Constraint Conflict)

### Initial Detection
```
[elaborate_constraints.py - Line 45]
INTEL_ERROR  : Clock constraint conflict detected [Tue Jan  4 12:34:26 2026]
INTEL_ERROR  : CONSTRAINT-101: Multiple definitions found for clock 'clk_core'
```

### Execution Context
```
Script Hierarchy:
  main.py (level 1)
    └─> synthesis.py (level 1)
          └─> elaborate_constraints.py (level 2) ← ERROR HERE
```

### Context-Rich Query Assembly

**1. Log Context (500 lines around error):**
```
Initializing ::ivar(sdc_files) = '[constraints/timing_main.sdc, constraints/clock_defs.sdc, constraints/io_timing.sdc]'
Processing constraint file: constraints/timing_main.sdc
  Found clock definition: clk_core period=400ps
Processing constraint file: constraints/clock_defs.sdc
  Found clock definition: clk_core period=500ps ← CONFLICT!
INTEL_ERROR  : CONSTRAINT-101: Multiple definitions found for clock 'clk_core'
```

**2. Script Code Context (elaborate_constraints.py):**
```python
def process_sdc_files(sdc_files):
    log(f"Initializing ::ivar(sdc_files) = '{sdc_files}'", "INFO")
    for sdc in sdc_files:
        log(f"Processing constraint file: {sdc}", "INFO")
        # Read and validate constraints
        validate_clock_definitions(sdc)
```

**3. Parent Script Context (synthesis.py):**
```python
sdc_files = [
    "constraints/timing_main.sdc",
    "constraints/clock_defs.sdc", 
    "constraints/io_timing.sdc"
]
result = elaborate_constraints.process_sdc_files(sdc_files)
```

**4. ivar Context:**
```
Initializing ::ivar(sdc_files) = '[constraints/timing_main.sdc, constraints/clock_defs.sdc, constraints/io_timing.sdc]'
```

### Collateral Chain Discovery

**Step 1: extract_file_paths() discovers mentioned files:**
- ✓ `constraints/timing_main.sdc`
- ✓ `constraints/clock_defs.sdc` ← ROOT CAUSE FILE
- ✓ `constraints/io_timing.sdc`

**Step 2: VS Code LLM reads timing_main.sdc:**
```tcl
# Main timing constraints
create_clock -name clk_core -period 400 [get_ports clk]
set_clock_uncertainty 0.100 [get_clocks clk_core]
```
**Analysis:** Defines clk_core with 400ps period

**Step 3: VS Code LLM reads clock_defs.sdc:**
```tcl
# Clock definitions for design
# Generated from timing spec v2.1

# Core logic clock - 2.0GHz target
# WARNING: This conflicts with timing_main.sdc!
# timing_main.sdc defines 400ps, but this file redefines as 500ps
# This is causing CONSTRAINT-101 error in synthesis flow

# Conflicting definition - should be 400ps, not 500ps
create_clock -name clk_core -period 500 [get_ports clk]
```
**Analysis:** ⚠️ **ROOT CAUSE FOUND!** Redefines clk_core with 500ps period

**Step 4: search_log_context(keywords=["clk_core", "clock", "period"]):**
```
Match 1: "Found clock definition: clk_core period=400ps"
Match 2: "Found clock definition: clk_core period=500ps"
Match 3: "Multiple definitions found for clock 'clk_core'"
```

### Resolution Path
1. **Immediate Fix:** Remove duplicate definition in `clock_defs.sdc` line 13
2. **Proper Fix:** Consolidate clock definitions in one file (timing_main.sdc)
3. **Validation:** Re-run synthesis phase, verify single clock definition

---

## ERROR 2: DRC-045 (Design Rule Violation) - Multi-Script Error

### Initial Detection (Script 1)
```
[placement.py - Line 72]
INTEL_ERROR  : Design rule check failed [Tue Jan  4 12:34:29 2026]
INTEL_ERROR  : DRC-045: Metal layer M3 spacing violation detected in 8 locations
```

### Initial Detection (Script 2)
```
[routing.py - Line 89]
INTEL_ERROR  : Design rule check failed [Tue Jan  4 12:34:32 2026]
INTEL_ERROR  : DRC-045: Metal layer M3 spacing violation detected in 15 locations
```

### Execution Context
```
Script Hierarchy (placement.py):
  main.py (level 1)
    └─> place_route.py (level 1)
          └─> placement.py (level 2) ← ERROR HERE (8 violations)

Script Hierarchy (routing.py):
  main.py (level 1)
    └─> place_route.py (level 1)
          └─> routing.py (level 2) ← ERROR HERE (15 violations)
                └─> detail_route.py (level 3)
```

### Context-Rich Query Assembly (placement.py)

**1. Log Context:**
```
Overriding ::ivar(target_density) = '0.78' (prev. value = '0.75')
Initializing ::ivar(placement_effort) = 'high'
Running placement with density target: 0.78
Placement complete: 12,450 cells placed
Running DRC check on placement...
INTEL_ERROR  : DRC-045: Metal layer M3 spacing violation detected in 8 locations
  Violation details: tech/drc_rules.txt section M3_SPACING
```

**2. Script Code Context (placement.py):**
```python
def run_placement():
    log(f"Overriding ::ivar(target_density) = '{TARGET_DENSITY}' (prev. value = '0.75')", "INFO")
    log(f"Running placement with density target: {TARGET_DENSITY}", "INFO")
    
    # High density placementDRC
    cell_count = 12450
    log(f"Placement complete: {cell_count} cells placed", "INFO")
    
    # DRC check
    violations = check_drc_rules("tech/drc_rules.txt")
```

**3. Parent Script Context (place_route.py):**
```python
TARGET_DENSITY = 0.78  # High density target
placement.run_placement()
```

**4. ivar Context:**
```
Overriding ::ivar(target_density) = '0.78' (prev. value = '0.75')
Initializing ::ivar(placement_effort) = 'high'
```

### Context-Rich Query Assembly (routing.py)

**1. Log Context:**
```
Initializing ::ivar(routing_layers) = '[M1, M2, M3, M4, M5, M6, M7, M8, M9]'
Processing routing guides from: routing/route_guides.tcl
Running global routing...
INTEL_WARNING: 12 routing vias exceed current density limits [Tue Jan  4 12:34:31 2026]
Running detailed routing...
INTEL_ERROR  : DRC-045: Metal layer M3 spacing violation detected in 15 locations
  Violation type: minimum spacing rule violated
  Affected layer: M3
  Reference: tech/drc_rules.txt
```

**2. Script Code Context (routing.py):**
```python
def run_routing():
    log(f"Initializing ::ivar(routing_layers) = '{ROUTING_LAYERS}'", "INFO")
    log("Processing routing guides from: routing/route_guides.tcl", "INFO")
    
    violations = []
    if via_count > 800:
        log(f"{via_density_issues} routing vias exceed current density limits", "WARNING")
    
    drc_violations = check_detailed_routing("tech/drc_rules.txt")
```

**3. ivar Context:**
```
Initializing ::ivar(routing_layers) = '[M1, M2, M3, M4, M5, M6, M7, M8, M9]'
```

### Collateral Chain Discovery

**Step 1: extract_file_paths() discovers:**
- ✓ `tech/drc_rules.txt` ← ROOT CAUSE FILE
- ✓ `routing/route_guides.tcl`
- ✓ `placement/density_rules.tcl`

**Step 2: VS Code LLM reads tech/drc_rules.txt:**
```
=== Metal Layer 3 (M3) Rules ===
M3: width=0.040um, spacing=0.048um  # STRICT SPACING!
M3_MIN_SPACING: 0.048um (parallel run length < 2um)
M3_MIN_SPACING: 0.060um (parallel run length >= 2um)

# DRC-045 Root Cause Analysis:
# The M3 layer has strict spacing requirements (0.048um minimum)
# When placement density exceeds 0.75, timing-driven routing creates
# congestion that forces M3 wires closer than 0.048um
# 
# Current design uses density=0.78 (see placement/density_rules.tcl)
# This high density + timing pressure = M3 spacing violations
```
**Analysis:** ⚠️ **ROOT CAUSE FOUND!** M3 requires 0.048um spacing, violated by high density

**Step 3: VS Code LLM reads placement/density_rules.tcl:**
```tcl
# Placement density targets
set_placement_density 0.78  # HIGH DENSITY!

# Note: Densities above 0.75 may cause routing congestion
# especially on lower metal layers (M1-M4)
```
**Analysis:** High density (0.78) causes routing congestion

**Step 4: VS Code LLM reads routing/route_guides.tcl:**
```tcl
# Routing layer assignments
set_route_layer_preference M1 horizontal
set_route_layer_preference M2 vertical  
set_route_layer_preference M3 horizontal  # M3 used for signal routing
set_route_layer_preference M4 vertical
```
**Analysis:** M3 used for horizontal signal routing, increases congestion

**Step 5: search_log_context(keywords=["M3", "spacing", "density", "0.78"]):**
```
Match 1: "target_density = '0.78'"
Match 2: "Metal layer M3 spacing violation detected in 8 locations"
Match 3: "12 routing vias exceed current density limits"
Match 4: "Metal layer M3 spacing violation detected in 15 locations"
```

### Chain Analysis
```
High Density (0.78)
  ↓
placement.py: 8 M3 violations (initial placement congestion)
  ↓
routing.py: 12 via density warnings (routing struggles with congestion)
  ↓
routing.py: 15 M3 violations (detailed routing violates 0.048um spacing)
  ↓
Total: 23 M3 spacing violations across placement + routing
```

### Resolution Path
1. **Immediate Fix:** Reduce placement density from 0.78 to 0.70 in `placement/density_rules.tcl`
2. **Alternative:** Move critical signals to M4/M5 layers (larger spacing rules)
3. **Long-term:** Redesign floorplan to reduce routing congestion hotspots

---

## WARNING 1: Via Current Density (routing.py)

### Initial Detection
```
[routing.py - Line 78]
INTEL_WARNING: 12 routing vias exceed current density limits [Tue Jan  4 12:34:31 2026]
INTEL_WARNING: Via current violations detected in power grid
```

### Execution Context
```
Script Hierarchy:
  main.py (level 1)
    └─> place_route.py (level 1)
          └─> routing.py (level 2) ← WARNING HERE
                └─> detail_route.py (level 3)
```

### Context-Rich Query Assembly

**1. Log Context:**
```
Running global routing...
  Routing 24,890 nets across 9 metal layers
  Via count: 18,234 vias
INTEL_WARNING: 12 routing vias exceed current density limits
  Violation type: electromigration risk
  Affected vias: M2_M3 (7 vias), M3_M4 (5 vias)
```

**2. Script Code Context:**
```python
via_count = 18234
via_density_issues = 12
if via_count > 800:
    log(f"{via_density_issues} routing vias exceed current density limits", "WARNING")
    log("Via current violations detected in power grid", "WARNING")
```

### Collateral Chain Discovery

**Step 1: extract_file_paths() discovers:**
- ✓ `routing/route_guides.tcl`
- ✓ `tech/drc_rules.txt` (via rules section)

**Step 2: VS Code LLM reads routing/route_guides.tcl:**
```tcl
# Via rules
set_via_rule M2_M3 -cut_spacing 0.080
set_via_rule M3_M4 -cut_spacing 0.090

# Via density limits for electromigration
# Max current per via: 2.0mA (M2_M3), 2.5mA (M3_M4)
```

**Step 3: VS Code LLM reads tech/drc_rules.txt:**
```
=== Via Current Density Rules ===
M2_M3_VIA: max_current=2.0mA, spacing=0.080um
M3_M4_VIA: max_current=2.5mA, spacing=0.090um

# Via violations occur when:
# 1. Power grid has insufficient via arrays
# 2. Signal routing creates current crowding
```

### Chain Analysis
```
High Placement Density (0.78)
  ↓
More routing congestion
  ↓
18,234 vias needed (high via count)
  ↓
12 vias exceed current density (electromigration risk)
  ↓
Potential reliability issues
```

### Resolution Path
1. Add via arrays in power grid (floorplan/partition_defs.tcl)
2. Reduce signal routing density on M2/M3 layers
3. Use wider metal widths for high-current nets

---

## ERROR 3: ORPHAN-001 (Untracked Error)

### Initial Detection
```
[Outside any script context - Line 65]
INTEL_ERROR  : ORPHAN-001: Unexpected error occurred outside script execution
INTEL_ERROR  : Check system logs for details
```

### Execution Context
```
NO SCRIPT CONTEXT - Error occurred between script_stop and next script_start
```

### Context-Rich Query Assembly

**1. Log Context:**
```
script_stop: synthesis.py (type=file, level=1, time=0.45 seconds) [Tue Jan  4 12:34:27 2026]
INTEL_ERROR  : ORPHAN-001: Unexpected error occurred outside script execution ← NO PARENT!
INTEL_ERROR  : Check system logs for details
script_start: place_route.py (type=file, level=1) [Tue Jan  4 12:34:27 2026]
```

**2. Script Code Context:**
```
NO SCRIPT - Error is "orphan" (outside execution tree)
```

**3. Parent Script Context:**
```
NO PARENT - main.py already completed synthesis.py and moving to place_route.py
```

**4. ivar Context:**
```
NO IVAR CHANGES - No variables modified at error time
```

### Collateral Chain Discovery

**Step 1: search_log_context(keywords=["ORPHAN", "system", "between"]):**
```
Match 1: "script_stop: synthesis.py"
Match 2: "ORPHAN-001: Unexpected error occurred outside script execution"
Match 3: "Check system logs for details"
Match 4: "script_start: place_route.py"
```

**Step 2: Temporal analysis with get_execution_timeline():**
```
Timeline Gap Analysis:
  12:34:27 - synthesis.py stops
  12:34:27 - ORPHAN-001 error (same timestamp!)
  12:34:27 - place_route.py starts
  
Gap: 0 seconds (error during phase transition)
```

**Step 3: extract_file_paths() discovers:**
- ✓ No file paths mentioned in orphan error
- ✓ Need to check system-level files:
  - `/var/log/synthesis_tool.log`
  - `setup.py` (environment initialization)
  - `scripts/init_env.tcl`

**Step 4: VS Code LLM reads scripts/init_env.tcl:**
```tcl
# Environment initialization
set DESIGN_DIR "/proj/vlsi/designs/test_design"
set LIB_DIR "/proj/vlsi/libs"

# Tool setup
source /proj/vlsi/scripts/common/tool_init.tcl

# Check for required environment variables
if {![info exists env(DESIGN_TOP)]} {
    # Missing DESIGN_TOP could cause orphan errors
    puts "ERROR: DESIGN_TOP not set"
}
```
**Analysis:** Possible environment variable issue during phase transition

### Chain Analysis
```
synthesis.py completes
  ↓
Environment cleanup/transition
  ↓
Possible missing environment variable (DESIGN_TOP?)
  ↓
ORPHAN-001 error (no script context)
  ↓
place_route.py starts successfully (error doesn't block flow)
```

### Resolution Path
1. Check system logs: `/var/log/synthesis_tool.log`
2. Verify environment variables persist across phase transitions
3. Add error handling in main.py between phase transitions
4. Review scripts/init_env.tcl for missing variable checks

---

## ERROR 4: TIMING-200 (Setup Timing Violation)

### Initial Detection
```
[timing_analysis.py - Line 103]
INTEL_ERROR  : Setup timing violation detected [Tue Jan  4 12:34:37 2026]
INTEL_ERROR  : TIMING-200: Path delay exceeds clock period
INTEL_ERROR  : Critical path: cpu/alu/adder failing setup on clk_core
```

### Execution Context
```
Script Hierarchy:
  main.py (level 1)
    └─> verification.py (level 1)
          └─> timing_analysis.py (level 2) ← ERROR HERE
```

### Context-Rich Query Assembly

**1. Log Context:**
```
Initializing ::ivar(timing_corners) = '[slow_corner, typical_corner, fast_corner]'
Overriding ::ivar(clock_period) = '400' (prev. value = '500')
Running static timing analysis on slow_corner...
Analyzing critical paths...
INTEL_ERROR  : TIMING-200: Path delay exceeds clock period
INTEL_ERROR  : Critical path: cpu/alu/adder failing setup on clk_core
  Path delay: 445ps
  Required time: 400ps
  Slack: -45ps (VIOLATED)
  Report: reports/timing_violations.rpt
```

**2. Script Code Context (timing_analysis.py):**
```python
def run_timing_analysis():
    log(f"Initializing ::ivar(timing_corners) = '{CORNERS}'", "INFO")
    log(f"Overriding ::ivar(clock_period) = '400' (prev. value = '500')", "INFO")
    
    worst_slack = -45  # ps
    if worst_slack < 0:
        log(f"Path delay: {abs(worst_slack) + 400}ps", "ERROR")
        log(f"Report: reports/timing_violations.rpt", "ERROR")
```

**3. Parent Script Context (verification.py):**
```python
def run_verification():
    timing_result = timing_analysis.run_timing_analysis()
```

**4. ivar Context:**
```
Initializing ::ivar(timing_corners) = '[slow_corner, typical_corner, fast_corner]'
Overriding ::ivar(clock_period) = '400' (prev. value = '500')  ← Fixed from CONSTRAINT-101!
```

### Collateral Chain Discovery

**Step 1: extract_file_paths() discovers:**
- ✓ `reports/timing_violations.rpt` ← ROOT CAUSE FILE
- ✓ `constraints/timing_main.sdc`

**Step 2: VS Code LLM reads reports/timing_violations.rpt:**
```
========================================
TIMING VIOLATION REPORT
========================================

Clock: clk_core
Period: 400ps
Worst Slack: -45ps (VIOLATED)

Critical Path Details:
Path: cpu_core_inst/alu_inst/adder
Startpoint: alu_a_reg[7]/CK (rising edge triggered)
Endpoint: alu_result_reg[8]/D (rising edge triggered)
Path Type: setup

Delay Breakdown:
  Clock network delay (source):     50ps
  Register clk-to-q:                85ps
  Logic delay (3 levels):          270ps  ← BOTTLENECK!
    - AND gate (input logic):       90ps
    - XOR gate (adder core):       120ps
    - AND gate (carry chain):       60ps
  Net delay (interconnect):         95ps
  Setup time requirement:           45ps
  ─────────────────────────────────────
  Total delay:                     445ps
  Required time:                   400ps
  ─────────────────────────────────────
  Slack:                           -45ps (VIOLATED!)

ROOT CAUSE ANALYSIS:
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
The adder logic has 3 levels of gates consuming 270ps
This is excessive for a 400ps clock period target

Recommended fixes:
1. Pipeline the ALU (split into 2 stages) → Reduces logic levels
2. Use faster standard cells (high-VT → low-VT) → Reduces gate delay
3. Optimize carry chain (use carry-lookahead) → Reduces XOR delay
4. Relax clock period to 450ps (if spec allows) → Increases slack
```
**Analysis:** ⚠️ **ROOT CAUSE FOUND!** 3-level adder logic takes 270ps, too slow for 400ps clock

**Step 3: VS Code LLM reads constraints/timing_main.sdc:**
```tcl
# Main timing constraints
create_clock -name clk_core -period 400 [get_ports clk]  # 2.5GHz target
set_clock_uncertainty 0.100 [get_clocks clk_core]

# Input delays
set_input_delay -clock clk_core -max 80 [get_ports data_in*]

# Output delays  
set_output_delay -clock clk_core -max 60 [get_ports data_out*]
```
**Analysis:** 400ps clock period is aggressive for 3-level logic

**Step 4: search_log_context(keywords=["445ps", "400ps", "alu", "adder", "slack"]):**
```
Match 1: "clock_period = '400' (prev. value = '500')"
Match 2: "Path delay: 445ps"
Match 3: "Required time: 400ps"
Match 4: "Slack: -45ps (VIOLATED)"
Match 5: "Critical path: cpu/alu/adder"
```

**Step 5: Correlation with CONSTRAINT-101:**
```
ivar history shows: clock_period changed from 500ps → 400ps
This change fixed CONSTRAINT-101 but exposed TIMING-200!

If clock_period were still 500ps:
  Path delay: 445ps
  Required: 500ps
  Slack: +55ps (PASSING)

But with 400ps target:
  Path delay: 445ps  
  Required: 400ps
  Slack: -45ps (FAILING)
```

### Chain Analysis
```
CONSTRAINT-101 Fixed (clock_period = 400ps)
  ↓
Tighter timing requirements
  ↓
ALU adder path (3 logic levels = 270ps)
  ↓
Total path delay = 445ps
  ↓
445ps > 400ps = -45ps slack
  ↓
TIMING-200 violation
```

### Interdependency with Other Errors
```
DRC-045 (M3 spacing violations from high density)
  ↓
Routing detours to avoid violations
  ↓
Increased net delay (95ps interconnect)
  ↓
Contributes to TIMING-200 path delay
  ↓
Timing violation worsened by routing issues
```

### Resolution Path
1. **Design Fix:** Pipeline ALU (split into 2 stages) - reduces logic levels
2. **Library Fix:** Use low-VT cells for adder - reduces gate delay by ~20%
3. **Constraint Fix:** Relax clock to 450ps if spec allows - adds 50ps margin
4. **Combined Fix:** Reduce placement density (fixes DRC-045) → reduces net delay → improves timing

---

## WARNING 2: Timing Margin (timing_analysis.py)

### Initial Detection
```
[timing_analysis.py - Line 118]
INTEL_WARNING: 23 paths have timing margin less than 50ps [Tue Jan  4 12:34:38 2026]
INTEL_WARNING: Timing closure may be difficult
```

### Execution Context
```
Same context as TIMING-200 (same script)
```

### Context-Rich Query Assembly

**1. Log Context:**
```
Running static timing analysis on slow_corner...
Analyzing 2,450 timing paths...
INTEL_ERROR  : TIMING-200: Path delay exceeds clock period
INTEL_WARNING: 23 paths have timing margin less than 50ps
INTEL_WARNING: Timing closure may be difficult
  Near-critical paths: cpu/alu/*, cpu/shifter/*, cpu/comparator/*
```

### Collateral Chain Discovery

**Step 1: VS Code LLM reads reports/timing_violations.rpt (section 2):**
```
Near-Critical Paths (slack < 50ps):
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Path 1: cpu/alu/multiplier     Slack: +12ps
Path 2: cpu/alu/divider         Slack: +8ps
Path 3: cpu/shifter/barrel_sh   Slack: +23ps
...
Path 23: cpu/comparator/eq_cmp  Slack: +45ps

These paths are vulnerable to:
- Process variation (slow silicon corner)
- Temperature effects (high temp = slower)
- Voltage droop (IR drop in power grid)
- Aging effects (NBTI degradation)

Risk: Any of these factors could push paths into violation
```
**Analysis:** 23 paths at risk, need margin improvement

### Chain Analysis
```
TIMING-200 (critical path @ -45ps)
  ↓
Aggressive optimization attempted
  ↓
23 other paths now marginally passing (< 50ps slack)
  ↓
WARNING: Low margin = high risk of future violations
  ↓
Need broader timing closure effort
```

### Resolution Path
1. Address TIMING-200 first (fixes worst violator)
2. Then optimize near-critical paths (23 paths < 50ps)
3. Target: All paths > 50ps margin for production robustness

---

## Complete Error/Warning Chain Summary

### Error Interdependencies

```
                    ┌─────────────────────────────────────┐
                    │      CONSTRAINT-101                 │
                    │  (Clock conflict: 400ps vs 500ps)   │
                    │  Collaterals:                       │
                    │    • timing_main.sdc (400ps)        │
                    │    • clock_defs.sdc (500ps) ← ROOT  │
                    └──────────────┬──────────────────────┘
                                   │
                         ┌─────────▼─────────┐
                         │   Fix: 400ps       │
                         │   (Tighter timing) │
                         └─────────┬──────────┘
                                   │
                    ┌──────────────▼────────────────┬─────────────────────┐
                    │                               │                     │
         ┌──────────▼───────────┐    ┌──────────────▼──────────┐  ┌──────▼──────┐
         │      DRC-045         │    │     TIMING-200           │  │ ORPHAN-001  │
         │   (M3 spacing)       │    │  (Setup violation)       │  │ (System err)│
         │   Collaterals:       │    │   Collaterals:           │  │ Collaterals:│
         │ • drc_rules.txt ←ROOT│◄───│ • timing_violations.rpt  │  │ • init_env  │
         │ • density_rules.tcl  │    │   ← ROOT (445ps path)    │  │   .tcl      │
         │ • route_guides.tcl   │    │ • timing_main.sdc        │  │             │
         └─────────┬────────────┘    └──────────┬───────────────┘  └─────────────┘
                   │                            │
                   │         ┌──────────────────┘
                   │         │
                   │    ┌────▼─────────────────────────┐
                   │    │  Via density WARNING         │
                   │    │  (12 vias over limit)        │
                   │    │  Caused by high routing load │
                   │    └──────────────────────────────┘
                   │
                   └───► Net delay increased (95ps)
                         │
                         └───► Worsens TIMING-200 slack
```

### Investigative Flow Using debug_server_v2 (Proactive Workflow)

1. **Initial Context Gathering:**
   ```
   parse_log_to_csv(test.log)
   → Creates CSVs with error hierarchy
   
   list_errors()
   → Returns: CONSTRAINT-101, DRC-045, ORPHAN-001, TIMING-200
   → User selects: CONSTRAINT-101
   ```

2. **Deep Dive on CONSTRAINT-101 (Proactive Investigation):**
   ```
   Step 1: Build initial context
   build_context_rich_query("CONSTRAINT-101", "elaborate_constraints.py")
   → Returns log + code + ivar context mentioning clock_defs.sdc
   
   Step 2: Scan context and proactively discover files
   extract_file_paths("CONSTRAINT-101")
   → Discovers: timing_main.sdc, clock_defs.sdc, io_timing.sdc
   
   Step 3: Proactively search for patterns
   search_log_context("CONSTRAINT-101", keywords=["clk_core", "period", "400", "500"])
   → Match 1: "Found clock definition: clk_core period=400ps"
   → Match 2: "Found clock definition: clk_core period=500ps"
   → Match 3: "Multiple definitions found for clock 'clk_core'"
   
   Step 4: Read discovered collateral files
   VS Code read_file("constraints/timing_main.sdc")
   → Finds: create_clock -name clk_core -period 400
   
   VS Code read_file("constraints/clock_defs.sdc")
   → Finds ROOT CAUSE: create_clock -name clk_core -period 500 (CONFLICT!)
   
   Step 5: Comprehensive analysis with enriched context
   → Initial context (execution tree) + discovered files + keyword matches
   → ROOT CAUSE: clock_defs.sdc line 13 redefines clk_core with conflicting period
   → RESOLUTION: Remove duplicate definition or consolidate in one file
   ```

3. **Deep Dive on DRC-045 (Multi-Script with Proactive Investigation):**
   ```
   Step 1: Check for multi-script ambiguity
   select_script("DRC-045")
   → Returns: [1] placement.py (8 violations), [2] routing.py (15 violations)
   → User selects: [1] placement.py
   
   Step 2: Build initial context
   build_context_rich_query("DRC-045", script_selection=1)
   → Returns context mentioning tech/drc_rules.txt, density_rules.tcl, 0.78 density
   
   Step 3: Proactively discover all related files
   extract_file_paths("DRC-045", script_selection=1)
   → Discovers: tech/drc_rules.txt, placement/density_rules.tcl, routing/route_guides.tcl
   
   Step 4: Proactively search for key patterns
   search_log_context("DRC-045", keywords=["M3", "spacing", "density", "0.78", "0.048"])
   → Match in placement.py: "target_density = '0.78'"
   → Match in placement.py: "Metal layer M3 spacing violation detected in 8 locations"
   → Match in routing.py: "Metal layer M3 spacing violation detected in 15 locations"
   → Correlation: Same pattern across both scripts!
   
   Step 5: Read discovered collateral files
   VS Code read_file("tech/drc_rules.txt")
   → Finds ROOT CAUSE: M3_MIN_SPACING: 0.048um (STRICT!)
   → Analysis: "When placement density exceeds 0.75, timing-driven routing creates
                congestion that forces M3 wires closer than 0.048um"
   
   VS Code read_file("placement/density_rules.tcl")
   → Finds: set_placement_density 0.78 (HIGH DENSITY!)
   → Note: "Densities above 0.75 may cause routing congestion"
   
   VS Code read_file("routing/route_guides.tcl")
   → Finds: M3 used for horizontal signal routing (increases congestion)
   
   Step 6: Investigate second script context
   build_context_rich_query("DRC-045", script_selection=2)  # routing.py
   → Shows same M3 violations, 15 locations (worsened from placement's 8)
   
   Step 7: Comprehensive cross-script analysis
   → ROOT CAUSE: density=0.78 in density_rules.tcl violates M3 spacing=0.048um in drc_rules.txt
   → PROPAGATION: placement.py (8 violations) → routing.py (15 violations)
   → RESOLUTION: Reduce density to 0.70 or move critical signals to M4/M5 layers
   ```

4. **Deep Dive on TIMING-200 (Proactive with Cross-Error Correlation):**
   ```
   Step 1: Build initial context
   build_context_rich_query("TIMING-200", "timing_analysis.py")
   → Returns context mentioning timing_violations.rpt, 445ps path, -45ps slack
   
   Step 2: Proactively discover report files
   extract_file_paths("TIMING-200")
   → Discovers: reports/timing_violations.rpt, constraints/timing_main.sdc
   
   Step 3: Proactively search for timing patterns
   search_log_context("TIMING-200", keywords=["445ps", "400ps", "clock_period", "alu", "adder"])
   → Match 1: "clock_period = '400' (prev. value = '500')" ← CONSTRAINT-101 fix!
   → Match 2: "Path delay: 445ps"
   → Match 3: "Required time: 400ps"
   → Match 4: "Slack: -45ps (VIOLATED)"
   → Match 5: "Critical path: cpu/alu/adder"
   
   Step 4: Get execution timeline for temporal analysis
   get_execution_timeline()
   → synthesis (0.45s) → place_route (0.78s) → verification (0.89s)
   → Timing analysis happened AFTER placement/routing
   → Insight: DRC-045 happened earlier, may have impacted routing quality
   
   Step 5: Read discovered report file
   VS Code read_file("reports/timing_violations.rpt")
   → Finds ROOT CAUSE: 3-level adder logic consuming 270ps (excessive!)
   → Delay breakdown: AND(90ps) + XOR(120ps) + AND(60ps) = 270ps
   → Net delay: 95ps (high due to routing detours from DRC-045!)
   → Total: 445ps vs 400ps requirement = -45ps slack
   
   Step 6: Cross-correlate with other errors
   search_log_context("TIMING-200", keywords=["M3", "net delay", "interconnect", "95ps"])
   → Finds: "Net delay (interconnect): 95ps"
   → Cross-reference with DRC-045: M3 spacing violations caused routing detours
   → Insight: DRC-045 worsened TIMING-200 by increasing net delay!
   
   Step 7: Trace ivar history for error dependencies
   search_log_context("TIMING-200", keywords=["clock_period", "500", "400"])
   → Finds: clock_period changed from 500ps → 400ps (fixed CONSTRAINT-101)
   → Analysis: If still 500ps, slack would be +55ps (passing)
   → Insight: CONSTRAINT-101 fix exposed TIMING-200!
   
   Step 8: Comprehensive multi-error analysis
   → PRIMARY ROOT CAUSE: 3-level ALU adder (270ps logic delay)
   → CONTRIBUTING FACTOR 1: CONSTRAINT-101 fix tightened clock to 400ps
   → CONTRIBUTING FACTOR 2: DRC-045 routing detours increased net delay to 95ps
   → RESOLUTION: Pipeline ALU (2 stages) + reduce density (fixes DRC-045) + optimize cells
   ```

5. **Orphan Investigation (Proactive Timeline Analysis):**
   ```
   Step 1: Build context for orphan error (no script)
   build_context_rich_query("ORPHAN-001")  # No script selection needed
   → Returns log context showing gap between synthesis.py and place_route.py
   
   Step 2: Proactively analyze execution timeline
   get_execution_timeline()
   → synthesis.py stops at 12:34:27 (0.45 seconds)
   → ORPHAN-001 error at 12:34:27 (SAME TIMESTAMP!)
   → place_route.py starts at 12:34:27 (0 second gap)
   → Insight: Error during phase transition, not blocking!
   
   Step 3: Proactively search for system-level patterns
   search_log_context("ORPHAN-001", keywords=["ORPHAN", "system", "environment", "transition"])
   → Match 1: "script_stop: synthesis.py"
   → Match 2: "ORPHAN-001: Unexpected error occurred outside script execution"
   → Match 3: "Check system logs for details"
   → Match 4: "script_start: place_route.py"
   → Insight: Error in inter-script transition period
   
   Step 4: Try to discover related files (may be limited for orphan)
   extract_file_paths("ORPHAN-001")
   → Limited results (orphan errors don't have script context)
   → Manually investigate: setup.py mentions scripts/init_env.tcl
   
   Step 5: Read system-level configuration files
   VS Code read_file("scripts/init_env.tcl")
   → Finds: Missing check for env(DESIGN_TOP)
   → Analysis: "if {![info exists env(DESIGN_TOP)]} { puts "ERROR: DESIGN_TOP not set" }"
   → Hypothesis: Environment variable lost during synthesis→place_route transition
   
   Step 6: Comprehensive orphan analysis
   → ROOT CAUSE: Environment variable (DESIGN_TOP) not preserved across phases
   → TIMING: Occurs at synthesis/place_route boundary (0-second gap)
   → IMPACT: Non-blocking (flow continues), but may cause later issues
   → RESOLUTION: Add environment persistence check in main.py between phases
   ```

6. **Cross-Error Correlation Summary:**
   ```
   After investigating all errors with proactive workflow:
   
   CONSTRAINT-101 → TIMING-200:
   - Fixing clock conflict (500ps→400ps) tightened timing requirements
   - Exposed previously-passing paths as violations
   - Correlation found via search_log_context(keywords=["clock_period", "500", "400"])
   
   DRC-045 → TIMING-200:
   - High density (0.78) caused M3 spacing violations
   - Routing tools detoured around violations
   - Increased net delay from 70ps → 95ps
   - Worsened TIMING-200 slack by 25ps
   - Correlation found via search_log_context(keywords=["M3", "net delay", "95ps"])
   
   Conclusion: Fixing DRC-045 (reduce density to 0.70) will:
   1. Eliminate M3 spacing violations directly
   2. Reduce net delay back to ~70ps
   3. Improve TIMING-200 slack by ~25ps (from -45ps to -20ps)
   4. Still need ALU pipeline to fully resolve TIMING-200
   ```

---

## Key Takeaways for LLM Investigation

### 1. Error Context Is Hierarchical
Each error has multiple context layers:
- **Immediate:** Error message + line number
- **Script:** Code that triggered error + parent scripts
- **Log:** Surrounding log lines + ivar changes
- **Collateral:** Files mentioned in logs (ROOT CAUSES!)

### 2. Collateral Files Hold Root Causes
Errors in execution scripts point to collateral files:
- **Constraints:** Clock conflicts, timing requirements
- **Technology:** DRC rules, layer specifications
- **Reports:** Detailed violation breakdowns
- **Scripts:** Configuration, initialization issues

### 3. Multi-Script Errors Require Correlation
DRC-045 appears in both placement.py and routing.py:
- **Same root cause** (M3 spacing + high density)
- **Progressive worsening** (8 violations → 15 violations)
- **Shared collateral** (drc_rules.txt affects both)

### 4. Errors Are Interdependent
Fixing one error can expose/worsen others:
- **CONSTRAINT-101 fix** (400ps clock) → **TIMING-200** exposed
- **DRC-045** (routing detours) → **TIMING-200** worsened (net delay)

### 5. Helper Tools Enable Discovery
- `extract_file_paths()`: Finds collateral files NOT in execution tree
- `search_log_context()`: Correlates patterns across hierarchy
- `get_execution_timeline()`: Identifies temporal relationships
- VS Code `read_file`: Reads collateral to find root causes

### 6. Proactive Investigation Pattern (v2 Workflow)
```
1. list_errors() → User picks error
2. build_context_rich_query() → Get initial context (log + code + ivar)
3. PROACTIVE DISCOVERY PHASE (scan context before analyzing):
   a. extract_file_paths() → Discover collateral files mentioned in logs
   b. search_log_context() → Find patterns, keywords, correlations
   c. get_execution_timeline() → Understand temporal relationships (if relevant)
4. ENRICHMENT PHASE (gather additional context):
   a. VS Code read_file → Read discovered collateral files
   b. VS Code read_file → Read related config/constraint/report files
5. COMPREHENSIVE ANALYSIS (with enriched context):
   a. Analyze execution tree context
   b. Analyze collateral file contents
   c. Synthesize root cause from all sources
6. CROSS-ERROR CORRELATION (if needed):
   a. search_log_context() with cross-error keywords
   b. Identify error dependencies and propagation
7. Repeat for related errors with learned insights
```

**Key Difference from Reactive Approach:**
- **Reactive (old):** Analyze → "need more info" → discover → analyze again
- **Proactive (v2):** Discover → enrich → analyze comprehensively (one pass)

This is the **v2 superiority**: Not a fixed pipeline, but a flexible toolkit for **proactive**, agent-driven investigation that discovers root causes in collateral files before attempting analysis!
