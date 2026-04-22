#!/usr/bin/env python3
"""
Create CSV files from CustomChopper violation files that can be opened in Excel
"""

import csv
import re
from pathlib import Path
from datetime import datetime
from collections import defaultdict

# Define the source directory
violations_dir = Path("/nfs/site/disks/zsc14.xne_rrfd.sd.004/vprasadp/for_custom_chopper")

def parse_violation_file(filepath):
    """Parse a violation file and extract structured data"""
    violations = []
    
    with open(filepath, 'r') as f:
        lines = f.readlines()
    
    # Skip header lines (lines starting with #)
    for line in lines:
        # Skip comments and separator lines
        if line.startswith('#') or line.startswith('-') or not line.strip():
            continue
        
        # Parse data line
        parts = line.split()
        if len(parts) >= 4:
            cell_name = parts[0]
            template = parts[1] if len(parts) > 1 else ''
            clock_name = parts[2] if len(parts) > 2 else ''
            scenario = parts[3] if len(parts) > 3 else ''
            
            violations.append({
                'Cell Name': cell_name,
                'Template': template,
                'Clock Name': clock_name,
                'Scenario': scenario,
                'CWID': parts[4] if len(parts) > 4 else '-',
                'CWSRC': parts[5] if len(parts) > 5 else '-',
                'UWID': parts[6] if len(parts) > 6 else '-',
                'GWID': parts[7] if len(parts) > 7 else '-',
            })
    
    return violations

partition_files = {
    'par_base_fabric_sa_right': violations_dir / 'par_base_fabric_sa_right_CustomChopperFound.txt',
    'par_base_pll_farm': violations_dir / 'par_base_pll_farm_CustomChopperFound.txt',
    'pard2d4uladda0': violations_dir / 'pard2d4uladda0_CustomChopperFound.txt',
    'pard2d4uladda1': violations_dir / 'pard2d4uladda1_CustomChopperFound.txt',
}

all_violations = {}
for partition_name, filepath in partition_files.items():
    if filepath.exists():
        violations = parse_violation_file(filepath)
        all_violations[partition_name] = violations
        print(f"Parsed {len(violations)} violations from {partition_name}")

# Create Summary CSV
summary_file = violations_dir / "CustomChopper_Summary.csv"
with open(summary_file, 'w', newline='') as f:
    writer = csv.writer(f)
    writer.writerow(['Partition', 'Total Violations', 'Unique Templates', 'Unique Clocks', 'File Date'])
    
    total_violations = 0
    for partition_name, violations in all_violations.items():
        if violations:
            templates = set(v['Template'] for v in violations)
            clocks = set(v['Clock Name'] for v in violations)
            filepath = partition_files[partition_name]
            file_time = datetime.fromtimestamp(filepath.stat().st_mtime)
            
            writer.writerow([
                partition_name,
                len(violations),
                len(templates),
                len(clocks),
                file_time.strftime('%Y-%m-%d %H:%M')
            ])
            total_violations += len(violations)
    
    writer.writerow(['TOTAL', total_violations, '-', '-', '-'])

print(f"\nCreated: {summary_file}")

# Create Detailed Stats CSV
detailed_file = violations_dir / "CustomChopper_Detailed_Stats.csv"
with open(detailed_file, 'w', newline='') as f:
    writer = csv.writer(f)
    writer.writerow(['Partition', 'Template', 'Clock Domain', 'Violation Count'])
    
    for partition_name, violations in sorted(all_violations.items()):
        if violations:
            # Count by template and clock
            stats = defaultdict(lambda: defaultdict(int))
            for v in violations:
                stats[v['Template']][v['Clock Name']] += 1
            
            for template in sorted(stats.keys()):
                for clock in sorted(stats[template].keys()):
                    writer.writerow([
                        partition_name,
                        template,
                        clock,
                        stats[template][clock]
                    ])

print(f"Created: {detailed_file}")

# Create Clock Domain Summary CSV
clock_file = violations_dir / "CustomChopper_Clock_Summary.csv"
with open(clock_file, 'w', newline='') as f:
    writer = csv.writer(f)
    writer.writerow(['Partition', 'Clock Domain', 'Violation Count'])
    
    for partition_name, violations in sorted(all_violations.items()):
        if violations:
            clock_counts = defaultdict(int)
            for v in violations:
                clock_counts[v['Clock Name']] += 1
            
            for clock, count in sorted(clock_counts.items(), key=lambda x: -x[1]):
                writer.writerow([partition_name, clock, count])

print(f"Created: {clock_file}")

# Create Template Summary CSV
template_file = violations_dir / "CustomChopper_Template_Summary.csv"
with open(template_file, 'w', newline='') as f:
    writer = csv.writer(f)
    writer.writerow(['Partition', 'Template', 'Violation Count'])
    
    for partition_name, violations in sorted(all_violations.items()):
        if violations:
            template_counts = defaultdict(int)
            for v in violations:
                template_counts[v['Template']] += 1
            
            for template, count in sorted(template_counts.items(), key=lambda x: -x[1]):
                writer.writerow([partition_name, template, count])

print(f"Created: {template_file}")

# Create individual partition CSV files
for partition_name, violations in all_violations.items():
    if violations:
        partition_file = violations_dir / f"CustomChopper_{partition_name}_Details.csv"
        with open(partition_file, 'w', newline='') as f:
            writer = csv.writer(f)
            writer.writerow(['Cell Name', 'Template', 'Clock Name', 'Scenario', 'CWID', 'CWSRC', 'UWID', 'GWID'])
            
            for v in violations:
                writer.writerow([
                    v['Cell Name'],
                    v['Template'],
                    v['Clock Name'],
                    v['Scenario'],
                    v['CWID'],
                    v['CWSRC'],
                    v['UWID'],
                    v['GWID']
                ])
        print(f"Created: {partition_file}")

print("\n" + "="*60)
print("All CSV files created successfully!")
print("These CSV files can be opened in Excel or any spreadsheet application.")
print("="*60)
