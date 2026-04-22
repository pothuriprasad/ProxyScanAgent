#!/usr/bin/env python3
"""
Script to analyze scan chain file and summarize chain lengths.
Format: <chain_number>,<register_name>
"""

import sys
from collections import defaultdict

def analyze_scan_chains(input_file):
    """Parse scan chain file and count registers per chain."""
    
    chain_counts = defaultdict(int)
    total_registers = 0
    
    print(f"Reading file: {input_file}")
    
    with open(input_file, 'r') as f:
        for line_num, line in enumerate(f, 1):
            line = line.strip()
            
            if not line:
                continue
            
            # Split by comma
            parts = line.split(',', 1)
            
            if len(parts) != 2:
                print(f"WARNING: Line {line_num} has unexpected format: {line[:100]}")
                continue
            
            chain_name = parts[0].strip()
            register_name = parts[1].strip()
            
            # Count register for this chain
            chain_counts[chain_name] += 1
            total_registers += 1
    
    return chain_counts, total_registers


def print_summary(chain_counts, total_registers):
    """Print summary statistics."""
    
    print("\n" + "="*80)
    print("SCAN CHAIN LENGTH SUMMARY")
    print("="*80)
    print()
    
    # Sort chains by name (numerical order)
    sorted_chains = sorted(chain_counts.items(), 
                          key=lambda x: int(x[0].replace('chain_', '')))
    
    print(f"{'Chain Name':<20} {'Register Count':>15}")
    print("-"*80)
    
    for chain_name, count in sorted_chains:
        print(f"{chain_name:<20} {count:>15,}")
    
    print("-"*80)
    print(f"{'Total Chains:':<20} {len(chain_counts):>15,}")
    print(f"{'Total Registers:':<20} {total_registers:>15,}")
    
    # Statistics
    counts = list(chain_counts.values())
    if counts:
        avg_length = sum(counts) / len(counts)
        min_length = min(counts)
        max_length = max(counts)
        
        print()
        print(f"{'Average Chain Length:':<20} {avg_length:>15,.1f}")
        print(f"{'Min Chain Length:':<20} {min_length:>15,}")
        print(f"{'Max Chain Length:':<20} {max_length:>15,}")
    
    print("="*80)


def save_detailed_report(chain_counts, total_registers, output_file):
    """Save detailed report to file."""
    
    sorted_chains = sorted(chain_counts.items(), 
                          key=lambda x: int(x[0].replace('chain_', '')))
    
    with open(output_file, 'w') as f:
        f.write("="*80 + "\n")
        f.write("SCAN CHAIN LENGTH SUMMARY\n")
        f.write("="*80 + "\n\n")
        
        f.write(f"{'Chain Name':<20} {'Register Count':>15}\n")
        f.write("-"*80 + "\n")
        
        for chain_name, count in sorted_chains:
            f.write(f"{chain_name:<20} {count:>15,}\n")
        
        f.write("-"*80 + "\n")
        f.write(f"{'Total Chains:':<20} {len(chain_counts):>15,}\n")
        f.write(f"{'Total Registers:':<20} {total_registers:>15,}\n")
        
        # Statistics
        counts = list(chain_counts.values())
        if counts:
            avg_length = sum(counts) / len(counts)
            min_length = min(counts)
            max_length = max(counts)
            
            f.write("\n")
            f.write(f"{'Average Chain Length:':<20} {avg_length:>15,.1f}\n")
            f.write(f"{'Min Chain Length:':<20} {min_length:>15,}\n")
            f.write(f"{'Max Chain Length:':<20} {max_length:>15,}\n")
        
        f.write("="*80 + "\n")
    
    print(f"\nDetailed report saved to: {output_file}")


def save_csv_report(chain_counts, output_file):
    """Save CSV format report."""
    
    sorted_chains = sorted(chain_counts.items(), 
                          key=lambda x: int(x[0].replace('chain_', '')))
    
    with open(output_file, 'w') as f:
        f.write("Chain_Name,Register_Count\n")
        
        for chain_name, count in sorted_chains:
            f.write(f"{chain_name},{count}\n")
    
    print(f"CSV report saved to: {output_file}")


if __name__ == "__main__":
    input_file = "/nfs/site/disks/zsc14.xne_rrfd.sd.004/vprasadp/flops_info_par_base_fabric_slice_0.txt"
    
    # Parse file
    chain_counts, total_registers = analyze_scan_chains(input_file)
    
    # Print summary to console
    print_summary(chain_counts, total_registers)
    
    # Save reports
    save_detailed_report(chain_counts, total_registers, 
                        "scan_chain_summary.rpt")
    save_csv_report(chain_counts, 
                   "scan_chain_summary.csv")
