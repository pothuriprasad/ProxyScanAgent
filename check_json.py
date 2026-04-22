#!/usr/bin/env python3
import json
import sys

json_file = '/nfs/site/disks/zsc14.xne_rrfd.sd.004/vprasadp/mcp.json_bac'

try:
    with open(json_file) as f:
        data = json.load(f)
    
    print("=" * 60)
    print("JSON SYNTAX CHECK RESULTS")
    print("=" * 60)
    print(f"✓ Valid JSON syntax")
    print(f"✓ Top-level keys: {list(data.keys())}")
    
    if 'servers' in data:
        servers = data['servers']
        print(f"✓ Number of servers configured: {len(servers)}")
        print(f"✓ Server names: {', '.join(servers.keys())}")
        
        for server_name, server_config in servers.items():
            print(f"\n  [{server_name}]")
            if 'type' in server_config:
                print(f"    - Type: {server_config['type']}")
            if 'command' in server_config:
                print(f"    - Command: {server_config['command']}")
    
    print("=" * 60)
    print("✓ No syntax errors found!")
    print("=" * 60)
    
except json.JSONDecodeError as e:
    print(f"✗ JSON syntax error: {e}")
    sys.exit(1)
except Exception as e:
    print(f"✗ Error: {e}")
    sys.exit(1)
