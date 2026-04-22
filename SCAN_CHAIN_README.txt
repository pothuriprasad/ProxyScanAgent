================================================================================
SCAN CHAIN INSERTION TOOL - QUICK START GUIDE
================================================================================

This tool inserts new flops into existing scan chains while maintaining the
395 flop maximum chain length constraint and performing automatic pin rewiring.

================================================================================
FILES IN THIS PACKAGE
================================================================================

1. insert_flops_to_scan_chains.tcl
   - Main Fusion Compiler script (performs actual insertion & rewiring)

2. insert_flops_to_scan_chains_standalone.py
   - Standalone analysis tool (capacity analysis, planning)

3. scan_chain_insertion_commands.tcl
   - Generated command file (ready to run in FC)

4. scan_chain_insertion_plan.rpt
   - Analysis report (capacity, planned distribution)

5. SCAN_CHAIN_REWIRING_SUMMARY.txt
   - Detailed technical documentation

6. This file (README)

================================================================================
QUICK START
================================================================================

STEP 1: Run standalone analysis (optional, for planning)
---------------------------------------------------------
cd /nfs/site/disks/zsc14.xne_rrfd.sd.004/vprasadp/GITHUB
python3 insert_flops_to_scan_chains_standalone.py

This will generate:
  - scan_chain_insertion_plan.rpt (capacity analysis)
  - scan_chain_insertion_commands.tcl (FC commands)


STEP 2: Execute in Fusion Compiler
-----------------------------------
# In Fusion Compiler shell:

source scan_chain_insertion_commands.tcl

# Or manually:
source insert_flops_to_scan_chains.tcl

insert_flops_to_scan_chains \
  "/nfs/site/disks/zsc14.xne_rrfd.sd.004/vprasadp/flops_info_par_base_fabric_slice_0.txt" \
  "/nfs/site/disks/zsc14.xne_rrfd.sd.029/npothura/1P0_Final/slice_0/Run_35a_Signoff_WARD_1/runs/par_base_fabric_slice_0/1278.6/apr_fc/Func_eco_new_cell_list.txt" \
  "scan_chain_insertion_report.txt"


STEP 3: Review results
----------------------
Check scan_chain_insertion_report.txt for:
  - Which chain each flop was inserted into
  - Rewiring status (REWIRED / REWIRE_FAILED)
  - Final chain lengths (all should be ≤ 395)

================================================================================
HOW IT WORKS
================================================================================

For each new flop:

1. FIND NEAREST CHAIN
   - Get flop's bounding box
   - Expand by 50µm steps (up to 5000µm)
   - Search for existing scan chain flops
   - Pick nearest flop in a chain with length < 395

2. REWIRE PINS
   - Disconnect existing_flop's SO from current net
   - Create new net: existing_flop/SO -> new_flop/SI
   - Connect new_flop/SO to original net

3. UPDATE TRACKING
   - Increment chain length counter
   - Record insertion details

VISUAL:
  Before: [Flop_A][SO]-------net_1------->[SI][Flop_B]
  After:  [Flop_A][SO]--new-->[SI][NEW][SO]--net_1-->[SI][Flop_B]

================================================================================
INPUT FILES
================================================================================

1. Existing chains file (comma-separated):
   Format: chain_name,flop_full_path
   Example: chain_100,module/submodule/flop_reg

2. New flops file (one per line):
   Format: flop_full_path
   Example: module/new_submodule/new_flop_reg

================================================================================
OUTPUT
================================================================================

Report format (comma-separated):
  new_flop,target_chain,nearest_existing_flop,distance,rewire_status

Summary includes:
  - Total new flops to insert
  - Successfully inserted (with rewire status)
  - Failed to find chain
  - Final chain lengths

================================================================================
CONSTRAINTS
================================================================================

- Maximum chain length: 395 flops
- Search step size: 50 microns
- Maximum search radius: 5000 microns (100 iterations)
- Only sequential cells are inserted (is_sequential == true)

================================================================================
TROUBLESHOOTING
================================================================================

Q: Some flops show "REWIRE_FAILED" status
A: This means the flop was inserted into a chain, but pin reconnection failed.
   Possible causes:
   - Scan pins not properly identified (check SO/SI naming)
   - Net disconnection/connection failed
   Action: Manually check these flops and rewire if needed

Q: Some flops failed to find a chain
A: No suitable chain found within 5000µm search radius with capacity < 395
   Possible causes:
   - Flop is too far from any existing chains
   - All nearby chains are at maximum capacity
   Action: Increase search radius or create new scan chain

Q: Chain exceeds 395 flops
A: Should not happen if script is working correctly
   Action: Check chain_lengths tracking logic

================================================================================
ADVANCED OPTIONS
================================================================================

To modify search parameters, edit insert_flops_to_scan_chains.tcl:

  set MAX_CHAIN_LENGTH 395    # Change maximum chain length
  set STEP_SIZE 50.0          # Change bbox expansion step (microns)
  set MAX_ITERATIONS 100      # Change maximum search radius

================================================================================
SUPPORT
================================================================================

For issues or questions:
1. Check SCAN_CHAIN_REWIRING_SUMMARY.txt for detailed documentation
2. Review Fusion Compiler output for error messages
3. Examine scan_chain_insertion_report.txt for specific failures

================================================================================
