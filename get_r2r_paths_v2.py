#!/usr/bin/env python3
"""
Query fc_shell RPC server for top 5 R2R paths - Alternative protocol
"""

import socket
import sys
import time

def send_fc_command_v2(host, port, command):
    """Send command using RPC protocol with proper formatting"""
    try:
        sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        sock.settimeout(30)
        print(f"Connecting to {host}:{port}...")
        sock.connect((host, port))
        print("Connected!")
        
        # Try different command formats
        formats = [
            f"remote_execute {command}\n",
            f"{command}\n",
            f"puts [{command}]\n",
            command + "\n",
        ]
        
        for idx, fmt in enumerate(formats):
            print(f"\nAttempt {idx+1}: Sending command in format {idx+1}...")
            print(f"  Command: {fmt.strip()}")
            
            sock.sendall(fmt.encode('utf-8'))
            time.sleep(0.5)
            
            # Try to receive
            sock.settimeout(5)
            response = b""
            try:
                while True:
                    chunk = sock.recv(8192)
                    if not chunk:
                        break
                    response += chunk
                    if len(response) > 100:  # Got some data
                        break
            except socket.timeout:
                pass
            
            if response:
                print(f"✓ Got response ({len(response)} bytes)")
                sock.close()
                return response.decode('utf-8', errors='ignore')
            else:
                print(f"✗ No response")
        
        sock.close()
        return None
    except Exception as e:
        return f"Error: {e}"

def main():
    HOST = "10.117.140.187"
    PORT = 8889
    
    print("=" * 70)
    print("Querying fc_shell for Top 5 R2R Paths - Protocol Discovery")
    print("=" * 70)
    
    # Simpler command first
    commands = [
        "pwd",
        "get_app_var synopsys_program_name",
        "report_timing -from [all_registers] -to [all_registers] -max_paths 5 -nosplit",
    ]
    
    for cmd in commands:
        print(f"\n{'='*70}")
        print(f"Testing command: {cmd}")
        print('='*70)
        response = send_fc_command_v2(HOST, PORT, cmd)
        
        if response and not response.startswith("Error"):
            print("\nResponse:")
            print("-" * 70)
            print(response)
            print("-" * 70)
            break
        else:
            print(f"Failed: {response}")
    
    print("\n" + "=" * 70)
    print("Query complete")

if __name__ == "__main__":
    main()
