#!/usr/bin/env python3
"""
Script: connect_new_flops_to_scan_chains.py
Purpose: Plan insertion of new flops into existing scan chains based on physical proximity
         while respecting maximum chain length of 395

This Python version can be used for planning and analysis without Fusion Compiler.
For actual implementation in FC, use the TCL version.

Inputs:
  1. File with existing scan chain information (chain_name,flop_name)
  2. File with new flops to be inserted

Algorithm:
  - For each new flop, find nearest existing flop in a chain with space
  - Plan to connect new flop between found flop and its successor
  - Expand search window if no suitable flop found
"""

import sys
import math
from collections import defaultdict
from typing import Dict, List, Tuple, Optional

# Configuration
MAX_CHAIN_LENGTH = 395
INITIAL_BBOX_EXPANSION = 50.0  # Initial expansion in microns
BBOX_INCREMENT = 50.0           # Increment for each iteration
MAX_BBOX_EXPANSION = 500.0      # Maximum bbox expansion

# Input files
SCAN_CHAIN_FILE = "/nfs/site/disks/zsc14.xne_rrfd.sd.004/vprasadp/flops_info_par_base_fabric_slice_0.txt"
NEW_FLOPS_FILE = "/nfs/site/disks/zsc14.xne_rrfd.sd.029/npothura/1P0_Final/slice_0/Run_35a_Signoff_WARD_1/runs/par_base_fabric_slice_0/1278.6/apr_fc/Func_eco_new_cell_list.txt"
OUTPUT_REPORT = "scan_chain_insertion_plan.rpt"
OUTPUT_COMMANDS = "scan_chain_insertion_commands.tcl"


class ScanChainManager:
    """Manage scan chain information and insertion planning"""
    
    def __init__(self, max_chain_length: int = MAX_CHAIN_LENGTH):
        self.max_chain_length = max_chain_length
        self.chain_flops: Dict[str, List[str]] = defaultdict(list)
        self.chain_lengths: Dict[str, int] = defaultdict(int)
        self.flop_to_chain: Dict[str, str] = {}
        self.flop_locations: Dict[str, Tuple[float, float]] = {}
        
    def parse_scan_chain_file(self, filename: str) -> bool:
        """Parse the scan chain CSV file"""
        print(f"INFO: Parsing scan chain file: {filename}")
        
        try:
            with open(filename, 'r') as f:
                for line_num, line in enumerate(f, 1):
                    line = line.strip()
                    if not line:
                        continue
                    
                    # Parse CSV: chain_name,flop_name
                    parts = line.split(',')
                    if len(parts) != 2:
                        print(f"WARNING: Line {line_num} has unexpected format: {line}")
                        continue
                    
                    chain_name = parts[0].strip()
                    flop_name = parts[1].strip()
                    
                    # Add flop to chain
                    self.chain_flops[chain_name].append(flop_name)
                    self.chain_lengths[chain_name] += 1
                    self.flop_to_chain[flop_name] = chain_name
                    
        except FileNotFoundError:
            print(f"ERROR: Cannot open file {filename}")
            return False
        
        # Print summary
        num_chains = len(self.chain_flops)
        total_flops = sum(self.chain_lengths.values())
        print(f"INFO: Parsed {num_chains} scan chains with {total_flops} total flops")
        
        # Show chain length distribution
        print("\nChain Length Summary:")
        print(f"{'Chain Name':<20} {'Length':>10}")
        print("-" * 32)
        
        for chain in sorted(self.chain_lengths.keys()):
            length = self.chain_lengths[chain]
            print(f"{chain:<20} {length:>10}")
        
        return True
    
    def read_new_flops(self, filename: str) -> List[str]:
        """Read the list of new flops to insert"""
        print(f"\nINFO: Reading new flops from: {filename}")
        
        new_flops = []
        try:
            with open(filename, 'r') as f:
                for line in f:
                    flop_name = line.strip()
                    if flop_name:
                        new_flops.append(flop_name)
        except FileNotFoundError:
            print(f"ERROR: Cannot open file {filename}")
            return []
        
        print(f"INFO: Found {len(new_flops)} new flops to insert")
        return new_flops
    
    def get_chain_for_flop(self, flop_name: str) -> Optional[str]:
        """Find which chain a flop belongs to"""
        return self.flop_to_chain.get(flop_name)
    
    def can_add_to_chain(self, chain_name: str) -> bool:
        """Check if a chain has room for another flop"""
        return self.chain_lengths[chain_name] < self.max_chain_length
    
    def add_flop_to_chain(self, new_flop: str, chain_name: str, after_flop: str):
        """Add a new flop to a chain after a specific flop"""
        if chain_name not in self.chain_flops:
            print(f"ERROR: Chain {chain_name} not found")
            return False
        
        # Find position to insert
        try:
            idx = self.chain_flops[chain_name].index(after_flop)
            self.chain_flops[chain_name].insert(idx + 1, new_flop)
        except ValueError:
            # If not found, append to end
            self.chain_flops[chain_name].append(new_flop)
        
        self.chain_lengths[chain_name] += 1
        self.flop_to_chain[new_flop] = chain_name
        
        print(f"  Added {new_flop} to {chain_name} after {after_flop}")
        print(f"  New chain length: {self.chain_lengths[chain_name]}")
        
        return True
    
    def find_suitable_chains(self) -> List[str]:
        """Find chains that have room for new flops"""
        suitable = []
        for chain, length in self.chain_lengths.items():
            if length < self.max_chain_length:
                suitable.append(chain)
        return suitable
    
    def generate_connection_commands(self, 
                                     new_flop: str, 
                                     existing_flop: str, 
                                     chain_name: str) -> str:
        """Generate TCL commands for connecting a flop"""
        commands = f"""
# Connect {new_flop} to chain {chain_name} via {existing_flop}
set existing_flop {{[get_cells {existing_flop}]}}
set new_flop {{[get_cells {new_flop}]}}

# Get existing flop's scan out pin
set so_pin [get_pins -of_objects $existing_flop -filter "pin_direction == out && (name =~ */SO || name =~ */Q)"]
set orig_net [get_nets -of_objects $so_pin]
set orig_net_name [get_object_name $orig_net]

# Get new flop's scan pins
set new_si [get_pins -of_objects $new_flop -filter "pin_direction == in && (name =~ */SI || name =~ */D)"]
set new_so [get_pins -of_objects $new_flop -filter "pin_direction == out && (name =~ */SO || name =~ */Q)"]

# Create new net name
set new_net_name "{existing_flop}_to_{new_flop}_scan"

# Disconnect existing flop's SO from original net
disconnect_net -objects [get_object_name $so_pin] $orig_net_name

# Create new net and connect: existing_flop/SO -> new_flop/SI
create_net $new_net_name
connect_net $new_net_name [list [get_object_name $so_pin] [get_object_name $new_si]]

# Connect new_flop/SO to original net
connect_net $orig_net_name [get_object_name $new_so]

puts "Connected {new_flop} to chain {chain_name}"
"""
        return commands


def plan_insertion_simple(manager: ScanChainManager, new_flops: List[str]) -> List[Dict]:
    """
    Simple insertion planning: distribute flops evenly across chains with space
    
    This version doesn't use physical proximity (since we don't have bbox info in Python)
    but demonstrates the chain length management logic.
    """
    print("\n" + "=" * 80)
    print("PLANNING FLOP INSERTION")
    print("=" * 80)
    
    results = []
    
    # Find chains with room
    suitable_chains = manager.find_suitable_chains()
    
    if not suitable_chains:
        print("ERROR: No chains have room for new flops")
        return results
    
    print(f"\nFound {len(suitable_chains)} chains with room for new flops")
    
    # Sort chains by available space (descending)
    chain_space = {chain: manager.max_chain_length - manager.chain_lengths[chain] 
                   for chain in suitable_chains}
    sorted_chains = sorted(chain_space.items(), key=lambda x: x[1], reverse=True)
    
    print("\nChains with available space:")
    for chain, space in sorted_chains[:10]:
        print(f"  {chain}: {space} slots available (current: {manager.chain_lengths[chain]})")
    
    # Distribute new flops
    chain_idx = 0
    
    for flop_num, new_flop in enumerate(new_flops, 1):
        # Find next chain with space
        attempts = 0
        while attempts < len(suitable_chains):
            current_chain = suitable_chains[chain_idx]
            
            if manager.can_add_to_chain(current_chain):
                # Get last flop in chain to connect after
                existing_flops = manager.chain_flops[current_chain]
                if existing_flops:
                    insert_after = existing_flops[-1]
                else:
                    insert_after = "CHAIN_START"
                
                # Record the insertion plan
                result = {
                    'new_flop': new_flop,
                    'chain': current_chain,
                    'insert_after': insert_after,
                    'chain_length_before': manager.chain_lengths[current_chain],
                    'status': 'PLANNED'
                }
                
                # Add to chain
                if existing_flops:
                    manager.add_flop_to_chain(new_flop, current_chain, insert_after)
                
                results.append(result)
                
                # Move to next chain (round-robin)
                chain_idx = (chain_idx + 1) % len(suitable_chains)
                break
            
            # Try next chain
            chain_idx = (chain_idx + 1) % len(suitable_chains)
            attempts += 1
        
        if attempts >= len(suitable_chains):
            print(f"WARNING: No suitable chain found for {new_flop}")
            results.append({
                'new_flop': new_flop,
                'chain': 'NONE',
                'insert_after': 'NONE',
                'chain_length_before': 0,
                'status': 'NO_CHAIN_AVAILABLE'
            })
        
        # Progress indicator
        if flop_num % 100 == 0:
            print(f"  Processed {flop_num}/{len(new_flops)} new flops...")
    
    return results


def write_reports(manager: ScanChainManager, results: List[Dict], 
                  output_report: str, output_commands: str):
    """Write planning report and TCL commands"""
    
    # Write text report
    with open(output_report, 'w') as f:
        f.write("# Scan Chain Insertion Plan\n")
        f.write(f"# Generated by: {sys.argv[0]}\n")
        f.write("#\n")
        f.write(f"{'New Flop':<50} {'Chain':<15} {'Insert After':<50} {'Status':<20}\n")
        f.write("=" * 136 + "\n")
        
        success_count = 0
        fail_count = 0
        
        for result in results:
            f.write(f"{result['new_flop']:<50} "
                   f"{result['chain']:<15} "
                   f"{result['insert_after']:<50} "
                   f"{result['status']:<20}\n")
            
            if result['status'] == 'PLANNED':
                success_count += 1
            else:
                fail_count += 1
        
        # Summary
        f.write("\n" + "=" * 136 + "\n")
        f.write("SUMMARY\n")
        f.write("=" * 136 + "\n")
        f.write(f"Total new flops: {len(results)}\n")
        f.write(f"Successfully planned: {success_count}\n")
        f.write(f"Failed to plan: {fail_count}\n")
        f.write("\nFinal Chain Lengths:\n")
        f.write(f"{'Chain Name':<20} {'Current Length':>15}\n")
        f.write("-" * 37 + "\n")
        
        for chain in sorted(manager.chain_lengths.keys()):
            f.write(f"{chain:<20} {manager.chain_lengths[chain]:>15}\n")
    
    print(f"\nReport written to: {output_report}")
    
    # Write TCL commands
    with open(output_commands, 'w') as f:
        f.write("# Scan Chain Insertion Commands\n")
        f.write("# Auto-generated TCL commands for Fusion Compiler\n")
        f.write("#\n")
        f.write("# Usage: source this file in Fusion Compiler\n")
        f.write("#\n\n")
        
        for result in results:
            if result['status'] == 'PLANNED' and result['insert_after'] != 'CHAIN_START':
                commands = manager.generate_connection_commands(
                    result['new_flop'],
                    result['insert_after'],
                    result['chain']
                )
                f.write(commands)
                f.write("\n")
    
    print(f"TCL commands written to: {output_commands}")


def main():
    """Main execution"""
    print("=" * 80)
    print("SCAN CHAIN INSERTION PLANNER")
    print("=" * 80)
    print(f"Max chain length: {MAX_CHAIN_LENGTH}")
    print(f"Scan chain file: {SCAN_CHAIN_FILE}")
    print(f"New flops file: {NEW_FLOPS_FILE}")
    print(f"Output report: {OUTPUT_REPORT}")
    print(f"Output commands: {OUTPUT_COMMANDS}")
    print("=" * 80 + "\n")
    
    # Initialize manager
    manager = ScanChainManager(MAX_CHAIN_LENGTH)
    
    # Parse scan chain file
    if not manager.parse_scan_chain_file(SCAN_CHAIN_FILE):
        print("ERROR: Failed to parse scan chain file")
        return 1
    
    # Read new flops
    new_flops = manager.read_new_flops(NEW_FLOPS_FILE)
    if not new_flops:
        print("ERROR: No new flops found")
        return 1
    
    # Plan insertion
    results = plan_insertion_simple(manager, new_flops)
    
    # Write reports
    write_reports(manager, results, OUTPUT_REPORT, OUTPUT_COMMANDS)
    
    # Final summary
    success_count = sum(1 for r in results if r['status'] == 'PLANNED')
    fail_count = len(results) - success_count
    
    print("\n" + "=" * 80)
    print("INSERTION PLANNING COMPLETE")
    print("=" * 80)
    print(f"Successfully planned: {success_count}")
    print(f"Failed: {fail_count}")
    print("=" * 80)
    
    return 0


if __name__ == "__main__":
    sys.exit(main())
