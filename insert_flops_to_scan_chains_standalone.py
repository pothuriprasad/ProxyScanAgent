#!/usr/bin/env python3
"""
Script to analyze and plan scan chain insertions for new flops.
This is a standalone analysis tool that doesn't require Fusion Compiler.
It generates a report and TCL commands that can be executed in FC.

The actual Fusion Compiler script will:
1. Find nearest flop in chain with capacity < 395
2. Perform pin rewiring:
   - Disconnect existing_flop's SO from current net
   - Connect existing_flop/SO -> new_flop/SI (new net)
   - Connect new_flop/SO -> original net (preserve downstream)

Usage: python3 insert_flops_to_scan_chains_standalone.py
"""

import sys
from collections import defaultdict

# Configuration
MAX_CHAIN_LENGTH = 395
EXISTING_CHAINS_FILE = "/nfs/site/disks/zsc14.xne_rrfd.sd.004/vprasadp/flops_info_par_base_fabric_slice_0.txt"
NEW_FLOPS_FILE = "/nfs/site/disks/zsc14.xne_rrfd.sd.029/npothura/1P0_Final/slice_0/Run_35a_Signoff_WARD_1/runs/par_base_fabric_slice_0/1278.6/apr_fc/Func_eco_new_cell_list.txt"
OUTPUT_REPORT = "scan_chain_insertion_plan.rpt"
OUTPUT_TCL = "scan_chain_insertion_commands.tcl"


def parse_existing_chains(filename):
    """Parse existing scan chains file and return chain lengths and flop mappings."""
    
    chain_lengths = defaultdict(int)
    chain_flops = {}  # flop_name -> chain_name
    flop_list_by_chain = defaultdict(list)  # chain_name -> [flop_names]
    
    print(f"Parsing existing scan chains from: {filename}")
    
    with open(filename, 'r') as f:
        for line in f:
            line = line.strip()
            if not line:
                continue
            
            parts = line.split(',', 1)
            if len(parts) != 2:
                continue
            
            chain_name = parts[0].strip()
            flop_name = parts[1].strip()
            
            chain_lengths[chain_name] += 1
            chain_flops[flop_name] = chain_name
            flop_list_by_chain[chain_name].append(flop_name)
    
    num_chains = len(chain_lengths)
    total_flops = sum(chain_lengths.values())
    
    print(f"  Found {num_chains} scan chains")
    print(f"  Total flops: {total_flops:,}")
    print()
    
    return chain_lengths, chain_flops, flop_list_by_chain


def read_new_flops(filename):
    """Read new flops/cells to be inserted."""
    
    print(f"Reading new cells from: {filename}")
    
    new_cells = []
    with open(filename, 'r') as f:
        for line in f:
            line = line.strip()
            if line:
                new_cells.append(line)
    
    print(f"  Found {len(new_cells):,} new cells")
    print()
    
    return new_cells


def analyze_insertion_strategy(chain_lengths, new_flops_count):
    """Analyze how to distribute new flops across chains."""
    
    print("Analyzing insertion strategy...")
    print()
    
    # Sort chains by current length (shortest first)
    sorted_chains = sorted(chain_lengths.items(), key=lambda x: x[1])
    
    # Calculate available capacity per chain
    available_capacity = {}
    total_capacity = 0
    
    for chain_name, length in sorted_chains:
        capacity = MAX_CHAIN_LENGTH - length
        available_capacity[chain_name] = capacity
        total_capacity += capacity
    
    print(f"Total capacity available: {total_capacity:,} slots")
    print(f"New flops to insert: {new_flops_count:,}")
    print()
    
    if new_flops_count > total_capacity:
        print(f"WARNING: Not enough capacity! Need {new_flops_count - total_capacity:,} more slots")
        print(f"  Consider creating new scan chains or increasing max length")
    else:
        print(f"✓ Sufficient capacity ({total_capacity - new_flops_count:,} slots remaining)")
    
    print()
    
    # Show chains with capacity
    print("Chains with available capacity:")
    print(f"{'Chain Name':<20} {'Current Length':>15} {'Available':>15}")
    print("-" * 52)
    
    for chain_name, capacity in sorted(available_capacity.items(), 
                                       key=lambda x: int(x[0].replace('chain_', ''))):
        length = chain_lengths[chain_name]
        if capacity > 0:
            print(f"{chain_name:<20} {length:>15,} {capacity:>15,}")
    
    print()
    
    return available_capacity


def generate_insertion_plan(chain_lengths, chain_flops, new_cells, output_file):
    """Generate insertion plan (simplified - requires FC for actual bbox queries)."""
    
    print(f"Generating insertion plan to: {output_file}")
    
    # Strategy: Distribute new flops across chains with capacity
    # In actual FC script, this would be based on physical proximity
    
    sorted_chains = sorted(chain_lengths.items(), key=lambda x: x[1])
    chain_index = 0
    
    insertions = []
    failed = []
    
    for cell_name in new_cells:
        # Find next chain with capacity
        inserted = False
        attempts = 0
        
        while attempts < len(sorted_chains):
            chain_name, length = sorted_chains[chain_index % len(sorted_chains)]
            
            if chain_lengths[chain_name] < MAX_CHAIN_LENGTH:
                # Insert into this chain
                insertions.append({
                    'cell': cell_name,
                    'chain': chain_name,
                    'prev_length': chain_lengths[chain_name]
                })
                chain_lengths[chain_name] += 1
                inserted = True
                chain_index += 1
                break
            
            chain_index += 1
            attempts += 1
        
        if not inserted:
            failed.append(cell_name)
    
    # Write report
    with open(output_file, 'w') as f:
        f.write("="*80 + "\n")
        f.write("SCAN CHAIN INSERTION PLAN\n")
        f.write("="*80 + "\n\n")
        f.write("NOTE: This is a simplified plan. Actual insertion in Fusion Compiler\n")
        f.write("      will use physical proximity (bbox expansion) to find best chains.\n\n")
        f.write(f"Total cells to insert: {len(new_cells):,}\n")
        f.write(f"Successfully planned: {len(insertions):,}\n")
        f.write(f"Failed (no capacity): {len(failed):,}\n\n")
        
        f.write("="*80 + "\n")
        f.write("PLANNED INSERTIONS\n")
        f.write("="*80 + "\n\n")
        f.write(f"{'Cell Name':<80} {'Target Chain':<15} {'Prev Len':<10}\n")
        f.write("-"*105 + "\n")
        
        for ins in insertions:
            f.write(f"{ins['cell']:<80} {ins['chain']:<15} {ins['prev_length']:<10}\n")
        
        if failed:
            f.write("\n")
            f.write("="*80 + "\n")
            f.write("FAILED INSERTIONS\n")
            f.write("="*80 + "\n\n")
            for cell in failed:
                f.write(f"{cell}\n")
        
        f.write("\n")
        f.write("="*80 + "\n")
        f.write("FINAL CHAIN LENGTHS\n")
        f.write("="*80 + "\n\n")
        
        sorted_final = sorted(chain_lengths.items(), 
                             key=lambda x: int(x[0].replace('chain_', '')))
        
        f.write(f"{'Chain Name':<20} {'Final Length':>15} {'Status':<20}\n")
        f.write("-"*56 + "\n")
        
        for chain_name, length in sorted_final:
            status = "OK" if length <= MAX_CHAIN_LENGTH else "EXCEEDS MAX!"
            f.write(f"{chain_name:<20} {length:>15,} {status:<20}\n")
    
    print(f"  Planned insertions: {len(insertions):,}")
    print(f"  Failed: {len(failed):,}")
    print()
    
    return insertions, failed


def generate_tcl_template(output_file):
    """Generate TCL script template for Fusion Compiler."""
    
    print(f"Generating TCL template to: {output_file}")
    
    with open(output_file, 'w') as f:
        f.write("# Scan Chain Insertion Script for Fusion Compiler\n")
        f.write("# Generated by standalone analysis tool\n")
        f.write(f"# Date: {__import__('datetime').datetime.now()}\n\n")
        
        f.write("# Source the main insertion script\n")
        f.write("source insert_flops_to_scan_chains.tcl\n\n")
        
        f.write("# Run the insertion\n")
        f.write("insert_flops_to_scan_chains \\\n")
        f.write(f'  "{EXISTING_CHAINS_FILE}" \\\n')
        f.write(f'  "{NEW_FLOPS_FILE}" \\\n')
        f.write('  "scan_chain_insertion_report.txt"\n\n')
        
        f.write("# This will:\n")
        f.write("# 1. Parse existing scan chains and track lengths\n")
        f.write("# 2. Read new flops list\n")
        f.write("# 3. For each new flop:\n")
        f.write("#    - Get bbox and expand by 50um steps\n")
        f.write("#    - Find nearest existing scan chain flop with capacity < 395\n")
        f.write("#    - Perform pin rewiring:\n")
        f.write("#      * Disconnect existing_flop/SO from current net\n")
        f.write("#      * Connect existing_flop/SO -> new_flop/SI (new net)\n")
        f.write("#      * Connect new_flop/SO -> original net\n")
        f.write("#    - Record the insertion and rewire status\n")
        f.write("# 4. Generate final report with chain lengths and rewiring results\n")
        f.write("#\n")
        f.write("# Rewiring visualization:\n")
        f.write("#   BEFORE: [existing_flop][SO]---net-->[SI][next_flop]\n")
        f.write("#   AFTER:  [existing_flop][SO]--new-->[SI][NEW][SO]---net-->[SI][next_flop]\n")
    
    print()


def main():
    print()
    print("="*80)
    print("SCAN CHAIN INSERTION PLANNER (Standalone)")
    print("="*80)
    print()
    
    # Step 1: Parse existing chains
    chain_lengths, chain_flops, flop_list_by_chain = parse_existing_chains(EXISTING_CHAINS_FILE)
    
    # Step 2: Read new cells
    new_cells = read_new_flops(NEW_FLOPS_FILE)
    
    # Step 3: Analyze capacity
    available_capacity = analyze_insertion_strategy(chain_lengths, len(new_cells))
    
    # Step 4: Generate simplified insertion plan
    # Note: This is a simplified plan. Actual FC script uses physical proximity
    insertions, failed = generate_insertion_plan(
        chain_lengths.copy(),  # Use copy to not modify original
        chain_flops,
        new_cells,
        OUTPUT_REPORT
    )
    
    # Step 5: Generate TCL template
    generate_tcl_template(OUTPUT_TCL)
    
    print("="*80)
    print("SUMMARY")
    print("="*80)
    print(f"Output report: {OUTPUT_REPORT}")
    print(f"TCL template: {OUTPUT_TCL}")
    print()
    print("Next steps:")
    print("1. Review the insertion plan in the report")
    print("2. Source the TCL script in Fusion Compiler:")
    print(f"   source {OUTPUT_TCL}")
    print("="*80)
    print()


if __name__ == "__main__":
    main()
