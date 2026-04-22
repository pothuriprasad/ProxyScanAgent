#!/usr/bin/env python3
"""
Create Excel report from CustomChopper violation files
"""

import pandas as pd
import re
from pathlib import Path
from datetime import datetime

# Define the source directory
violations_dir = Path("/nfs/site/disks/zsc14.xne_rrfd.sd.004/vprasadp/for_custom_chopper")

# Output file
output_file = violations_dir / "CustomChopper_Violations_Summary.xlsx"

def parse_violation_file(filepath):
    """Parse a violation file and extract structured data"""
    violations = []
    
    with open(filepath, 'r') as f:
        lines = f.readlines()
    
    # Skip header lines (lines starting with #)
    data_started = False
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
                'GWSRC': parts[8] if len(parts) > 8 else '-',
                'CAID': parts[9] if len(parts) > 9 else '-',
                'CASRC': parts[10] if len(parts) > 10 else '-',
                'UAID': parts[11] if len(parts) > 11 else '-',
            })
    
    return violations

# Create Excel writer
with pd.ExcelWriter(output_file, engine='openpyxl') as writer:
    
    # Sheet 1: Summary Statistics
    summary_data = {
        'Partition': [],
        'Total Violations': [],
        'Unique Templates': [],
        'Unique Clock Domains': [],
        'File Date': []
    }
    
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
            
            if violations:
                df = pd.DataFrame(violations)
                summary_data['Partition'].append(partition_name)
                summary_data['Total Violations'].append(len(violations))
                summary_data['Unique Templates'].append(df['Template'].nunique())
                summary_data['Unique Clock Domains'].append(df['Clock Name'].nunique())
                
                # Get file modification time
                file_time = datetime.fromtimestamp(filepath.stat().st_mtime)
                summary_data['File Date'].append(file_time.strftime('%Y-%m-%d %H:%M'))
    
    # Create summary DataFrame
    summary_df = pd.DataFrame(summary_data)
    summary_df.loc[len(summary_df)] = ['TOTAL', 
                                        summary_df['Total Violations'].sum(), 
                                        '-', '-', '-']
    summary_df.to_excel(writer, sheet_name='Summary', index=False)
    
    # Sheet 2: Detailed Statistics by Partition
    detailed_stats = []
    for partition_name, violations in all_violations.items():
        if violations:
            df = pd.DataFrame(violations)
            
            # Count by template
            for template in df['Template'].unique():
                template_df = df[df['Template'] == template]
                for clock in template_df['Clock Name'].unique():
                    count = len(template_df[template_df['Clock Name'] == clock])
                    detailed_stats.append({
                        'Partition': partition_name,
                        'Template': template,
                        'Clock Domain': clock,
                        'Violation Count': count
                    })
    
    if detailed_stats:
        detailed_df = pd.DataFrame(detailed_stats)
        detailed_df = detailed_df.sort_values(['Partition', 'Violation Count'], ascending=[True, False])
        detailed_df.to_excel(writer, sheet_name='Detailed Stats', index=False)
    
    # Sheet 3: Clock Domain Summary
    clock_summary = []
    for partition_name, violations in all_violations.items():
        if violations:
            df = pd.DataFrame(violations)
            for clock in df['Clock Name'].unique():
                count = len(df[df['Clock Name'] == clock])
                clock_summary.append({
                    'Partition': partition_name,
                    'Clock Domain': clock,
                    'Violation Count': count
                })
    
    if clock_summary:
        clock_df = pd.DataFrame(clock_summary)
        clock_df = clock_df.sort_values(['Partition', 'Violation Count'], ascending=[True, False])
        clock_df.to_excel(writer, sheet_name='Clock Domain Summary', index=False)
    
    # Individual sheets for each partition with full violation details
    for partition_name, violations in all_violations.items():
        if violations:
            df = pd.DataFrame(violations)
            # Truncate sheet name to 31 characters (Excel limit)
            sheet_name = partition_name[:31]
            df.to_excel(writer, sheet_name=sheet_name, index=False)
    
    # Sheet: Template Summary
    template_summary = []
    for partition_name, violations in all_violations.items():
        if violations:
            df = pd.DataFrame(violations)
            for template in df['Template'].unique():
                count = len(df[df['Template'] == template])
                template_summary.append({
                    'Partition': partition_name,
                    'Template': template,
                    'Violation Count': count
                })
    
    if template_summary:
        template_df = pd.DataFrame(template_summary)
        template_df = template_df.sort_values(['Template', 'Violation Count'], ascending=[True, False])
        template_df.to_excel(writer, sheet_name='Template Summary', index=False)

print(f"Excel file created successfully: {output_file}")
print(f"\nSheets created:")
print("  - Summary: Overall statistics by partition")
print("  - Detailed Stats: Violations by partition, template, and clock domain")
print("  - Clock Domain Summary: Violations grouped by clock domain")
print("  - Template Summary: Violations grouped by template type")
print("  - Individual partition sheets: Full violation details for each partition")
