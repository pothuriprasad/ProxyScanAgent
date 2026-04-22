# Test Case v2 - MCP Debug Server v2 Test Suite

## Purpose
Comprehensive test case for validating the enhanced MCP Debug Server v2 with iterative investigation capabilities.

**Key Feature:** Includes collateral files (constraints, scripts, rules) with embedded root causes that are NOT in the execution tree but can be discovered by v2's helper tools.

## Directory Structure

```
test_case_v2/
├── main.py                      # Entry point - orchestrates flow
├── setup.py → load_libs.py      # Setup phase
├── synthesis.py → elaborate_constraints.py  # ERROR: CONSTRAINT-101
├── place_route.py               # Placement and routing
│   ├── placement.py             # ERROR: DRC-045
│   └── routing.py → detail_route.py  # ERROR: DRC-045 (same)
├── verification.py → timing_analysis.py  # ERROR: TIMING-200
│
├── scripts/                     # Supporting scripts (NOT in exec tree)
│   ├── init_env.tcl            # Environment initialization
│   └── lib_loader.tcl          # Library loading procedures
│
├── constraints/                 # Timing constraints (ROOT CAUSES)
│   ├── timing_main.sdc         # Main constraints (clk_core=400ps)
│   ├── clock_defs.sdc          # ⚠️ ROOT CAUSE: Redefines clk_core=500ps!
│   └── io_timing.sdc           # I/O timing constraints
│
├── floorplan/                   # Floorplan definitions
│   └── partition_defs.tcl      # Die area and partitioning
│
├── placement/                   # Placement rules
│   └── density_rules.tcl       # Density targets (0.78)
│
├── routing/                     # Routing guides
│   └── route_guides.tcl        # Layer assignments, via rules
│
├── tech/                        # Technology rules (ROOT CAUSES)
│   └── drc_rules.txt          # ⚠️ ROOT CAUSE: M3 spacing=0.048um strict!
│
├── verification/                # Verification scripts
│   └── check_setup.tcl         # Design setup checks
│
└── reports/                     # Reports (ROOT CAUSES)
    └── timing_violations.rpt   # ⚠️ ROOT CAUSE: ALU path details
```

## Test Coverage

### 1. Execution Hierarchy
```
main.py
├── setup.py
│   └── load_libs.py
├── synthesis.py
│   └── elaborate_constraints.py (ERROR: CONSTRAINT-101)
├── place_route.py
│   ├── placement.py (ERROR: DRC-045)
│   └── routing.py (ERROR: DRC-045)
│       └── detail_route.py
└── verification.py
    └── timing_analysis.py (ERROR: TIMING-200)
```

### 2. Error Types

#### Direct Errors
- **CONSTRAINT-101**: Clock constraint conflict (in `elaborate_constraints.py`)
- **DRC-045**: Design rule violation (in BOTH `placement.py` AND `routing.py` - tests script selection)
- **TIMING-200**: Setup timing violation (in `timing_analysis.py`)

#### Orphan Error
- **ORPHAN-001**: Configuration file not found (outside any script in `main.py`)

#### Warnings
- Routing via current density warning (in `routing.py`)
- Hold violations on scan paths (in `timing_analysis.py`)

### 3. Feature Testing

#### Test `extract_file_paths` Tool
Files referenced in logs but NOT in execution tree:
- `scripts/init_env.tcl` ✓ (created)
- `scripts/lib_loader.tcl` ✓ (created)
- `constraints/timing_main.sdc` ✓ (created)
- `constraints/clock_defs.sdc` ✓ (created - contains ROOT CAUSE!)
- `constraints/io_timing.sdc` ✓ (created)
- `floorplan/partition_defs.tcl` ✓ (created)
- `placement/density_rules.tcl` ✓ (created)
- `routing/route_guides.tcl` ✓ (created)
- `tech/drc_rules.txt` ✓ (created - contains ROOT CAUSE!)
- `reports/timing_violations.rpt` ✓ (created - contains ROOT CAUSE!)

**v2 Advantage:** Can discover and analyze these files to find root causes!

#### Test `search_log_context` Tool
Keywords to search:
- `clock_period` - appears in multiple scripts
- `clk_core` - clock name
- `cpu/alu/adder` - timing path
- `M3` - metal layer
- `DRC-045` - error code
- `ivar` - variable definitions

#### Test `get_execution_timeline` Tool
Scripts with timing information:
- All scripts have start/stop timestamps
- Varying execution durations (0.08s - 0.2s)
- Can identify which scripts took longest

#### Test Script Selection
- Error **DRC-045** appears in TWO scripts: `placement.py` and `routing.py`
- Agent must present options and user must choose
- Tests the `select_script` tool's multiple script handling

## Running the Test

```bash
cd /nfs/site/disks/ddi_zsc10_ind_dev01/akshatku/log_analyzer_test_logs/test_case_v2
python3 main.py | tee test.log
```

## Root Causes Embedded in Collateral Files

### CONSTRAINT-101: Clock Constraint Conflict
**Location:** `constraints/clock_defs.sdc` line 13
```tcl
# Conflicting definition - should be 400ps, not 500ps
create_clock -name clk_core -period 500 [get_ports clk]
```
**Root Cause:** `timing_main.sdc` defines clk_core=400ps, but `clock_defs.sdc` redefines it as 500ps

**v2 Discovery Path:**
1. `list_errors()` → User picks CONSTRAINT-101
2. `build_context_rich_query()` → Gets log context mentioning clock_defs.sdc
3. `extract_file_paths()` → Discovers constraints/clock_defs.sdc
4. VS Code LLM reads the file → Finds conflicting period definition!

### DRC-045: Design Rule Violation (M3 Spacing)
**Location:** `tech/drc_rules.txt` lines 13-17
```
M3: width=0.040um, spacing=0.048um  # STRICT SPACING!
M3_MIN_SPACING: 0.048um (parallel run length < 2um)
M3_MIN_SPACING: 0.060um (parallel run length >= 2um)
```
**Root Cause:** High placement density (0.78) + timing-driven routing causes M3 wires to violate 0.048um spacing

**v2 Discovery Path:**
1. `select_script()` → User chooses between placement.py or routing.py
2. `build_context_rich_query()` → Gets context mentioning tech/drc_rules.txt
3. `extract_file_paths()` → Discovers tech/drc_rules.txt
4. `search_log_context(keywords=["M3", "spacing", "density"])` → Finds all M3 references
5. VS Code LLM reads drc_rules.txt → Understands strict M3 spacing requirements!

### TIMING-200: Setup Timing Violation
**Location:** `reports/timing_violations.rpt` lines 35-60
```
Path: cpu_core_inst/alu_inst/adder
Total delay: 445ps (exceeds 400ps clock period by 45ps)
Logic levels: 3 (AND-XOR-AND = 270ps)
```
**Root Cause:** ALU adder path has 3 logic levels taking 270ps + register/clock delays = 445ps > 400ps

**v2 Discovery Path:**
1. `build_context_rich_query()` → Gets context mentioning timing_violations.rpt
2. `extract_file_paths()` → Discovers reports/timing_violations.rpt
3. `search_log_context(keywords=["clk_core", "cpu/alu/adder", "slack"])` → Finds timing paths
4. VS Code LLM reads report → Sees detailed path breakdown and root cause analysis!

## Log Format
Matches actual VLSI flow logs with timestamps at EOL:
```
INTEL_INFO   : script_start : /path/to/script.py (type=file, level=1) [Mon Dec 22 19:24:24 2025]
INTEL_INFO   : ::ivar(variable_name) = 'value'
INTEL_ERROR  : INTEL_ERROR: Error message here (ERROR-CODE)
INTEL_INFO   : script_stop  : /path/to/script.py (type=file, level=1, time=0 seconds) [Mon Dec 22 19:24:24 2025]
```

## Expected Outputs

### CSV Files
- `file_map.csv` - Maps test.log to numeric ID
- `{N}_error_df.csv` - Error dataframe with hierarchy
- `{N}_ivars.csv` - Variable change history

### Test Scenarios

1. **Parse Log**
   ```python
   parse_log_to_csv(log_file="test.log")
   ```

2. **List Errors** (should return 4 unique errors)
   ```python
   list_errors(log_file="test.log")
   # Expected: CONSTRAINT-101, DRC-045, ORPHAN-001, TIMING-200
   ```

3. **Select Script for DRC-045** (should require user choice)
   ```python
   select_script(log_file="test.log", error="DRC-045")
   # Expected: selection_needed=True, options=[placement.py, routing.py]
   ```

4. **Build Context**
   ```python
   build_context_rich_query(log_file="test.log", error="DRC-045", script_selection=1)
   # Should build hierarchy: placement.py <- place_route.py <- main.py
   ```

5. **Extract File Paths** (should find 10+ files)
   ```python
   extract_file_paths(log_file="test.log", error="DRC-045", script_selection=1)
   # Expected: constraints/*.sdc, tech/drc_rules.txt, etc.
   ```

6. **Search Keywords**
   ```python
   search_log_context(log_file="test.log", error="DRC-045", keywords=["M3", "spacing"])
   # Expected: Matches in placement.py and routing.py logs
   ```

7. **Get Timeline**
   ```python
   get_execution_timeline(log_file="test.log")
   # Expected: 10 scripts with timestamps and durations
   ```

## Validation Checklist

- [ ] All 4 errors are correctly identified
- [ ] Orphan error is properly tagged and associated with main.py
- [ ] DRC-045 error requires script selection (2 options)
- [ ] File paths are extracted from log context
- [ ] Keyword search finds relevant matches
- [ ] Execution timeline shows proper timing
- [ ] ivar variables are tracked across scripts
- [ ] Hierarchy is correctly built for all errors
