# ProxyScanEco - Scan Chain Insertion and Analysis Tools

A comprehensive suite of tools for automated scan chain insertion, analysis, and rewiring in digital design flows using Synopsys Fusion Compiler.

## Overview

This repository contains Python and TCL scripts for managing scan chain insertion in RTL designs, with automatic capacity analysis, flop distribution, and pin rewiring capabilities. The tools maintain the 395 flop maximum chain length constraint while performing intelligent insertion and rewiring.

## Key Features

- **Automated Scan Chain Insertion**: Insert new flops into existing scan chains with automatic capacity management
- **Capacity Analysis**: Analyze current chain capacity and plan optimal flop distribution  
- **Pin Rewiring**: Automatic rewiring of scan pins (SI, SO, SE) after insertion
- **Fusion Compiler Integration**: Direct TCL scripts for Synopsys Fusion Compiler
- **RPC Support**: Remote procedure call integration for automated workflows
- **Violation Analysis**: Tools to create and analyze DFT violations
- **R2R Timing Analysis**: Register-to-register timing path analysis

## Main Tools

### Scan Chain Insertion
- `insert_flops_to_scan_chains.tcl` - Main Fusion Compiler insertion script
- `insert_flops_to_scan_chains_standalone.py` - Standalone analysis and planning tool
- `connect_new_flops_to_scan_chains.py` - Python-based flop connection tool
- `analyze_scan_chains.py` - Chain analysis and reporting

### Connectivity and Rewiring
- `connect_flops_from_csv.tcl` - Connect flops based on CSV specifications
- `connect_rpc_interactive.tcl` - Interactive RPC-based connection tool
- `find_nearest_flop.tcl` - Find optimal insertion points

### Analysis and Reporting
- `create_violations_csv.py` / `create_violations_xls.py` - Violation reporting
- `get_r2r_paths.py` / `get_r2r_timing.tcl` - R2R timing analysis
- `get_design_stats.tcl` - Design statistics generation

### Utilities
- `fc_rpc_client.py` - Fusion Compiler RPC client
- `dump_boundary_shapes.tcl` - Boundary shape extraction
- `find_redundant_tie_logic.tcl` - Logic optimization
- `downsize_routing_blockages.tcl` - Routing management

## Quick Start

### Option 1: Standalone Analysis
```bash
cd /path/to/workspace
python3 insert_flops_to_scan_chains_standalone.py
```

This generates:
- `scan_chain_insertion_plan.rpt` - Capacity analysis report
- `scan_chain_insertion_commands.tcl` - Ready-to-execute FC commands

### Option 2: Direct Fusion Compiler Integration
```tcl
# In Fusion Compiler shell:
source insert_flops_to_scan_chains.tcl
```

Or use the generated commands:
```tcl
source scan_chain_insertion_commands.tcl
```

## Documentation

- `SCAN_CHAIN_README.txt` - Detailed usage guide for scan chain tools
- `SCAN_CHAIN_REWIRING_SUMMARY.txt` - Technical documentation on rewiring process
- `R2R_TOP500_ANALYSIS.md` - R2R timing analysis methodology
- `PARTITION_TAGS_CHECKER_README.md` - Partition tag verification

## Requirements

- Python 3.x
- Synopsys Fusion Compiler
- TCL 8.5+
- Standard Python libraries: csv, json, re, argparse

## Repository Structure

```
.
├── Python Scripts (.py)     # Analysis and automation tools
├── TCL Scripts (.tcl)       # Fusion Compiler integration
├── Documentation (.md/.txt) # Usage guides and technical docs
├── Reports (.rpt)           # Generated analysis reports
└── Test Cases (CTHAITEST/)  # Test frameworks and examples
```

## Contributing

This is a proprietary toolset for DFT scan chain management. For questions or issues, contact the repository maintainer.

## License

Proprietary - Internal use only
