#!/usr/bin/env python3
"""
Query fc_shell RPC server for MCP (Multi-Corner Multi-Mode) information
"""

import socket
import sys

def query_rpc(host, port, command, timeout=10):
    """Send command to RPC server"""
    try:
        sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        sock.settimeout(timeout)
        sock.connect((host, port))
        
        # Send command with newline
        sock.sendall(f"{command}\n".encode('utf-8'))
        
        # Receive response
        response = b""
        sock.settimeout(5)
        try:
            while True:
                chunk = sock.recv(8192)
                if not chunk:
                    break
                response += chunk
        except socket.timeout:
            pass
        
        sock.close()
        return response.decode('utf-8', errors='ignore').strip()
    except Exception as e:
        return f"Error: {e}"

def main():
    HOST = "10.117.140.187"
    PORT = 8889
    
    print("=" * 70)
    print("MCP (Multi-Corner Multi-Mode) Information Query")
    print("=" * 70)
    print(f"RPC Server: {HOST}:{PORT}\n")
    
    # Try multiple commands to get scenario/corner information
    commands = [
        ("Number of scenarios", "llength [all_scenarios]"),
        ("Scenario names", "all_scenarios"),
        ("Current scenario", "current_scenario"),
        ("Scenarios (alt)", "sizeof_collection [get_scenarios *]"),
        ("Modes", "all_modes"),
        ("Corners", "all_pvt"),
    ]
    
    for label, cmd in commands:
        print(f"\n[{label}]")
        print(f"Command: {cmd}")
        response = query_rpc(HOST, PORT, cmd)
        
        if response and not response.startswith("Error"):
            print(f"Result: {response}")
        else:
            print(f"Failed: {response}")
        print("-" * 70)
    
    print("\nQuery complete")

if __name__ == "__main__":
    main()
