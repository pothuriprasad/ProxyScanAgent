#!/usr/bin/env python3
"""
Query fc_shell RPC server for top 5 R2R (Register-to-Register) timing paths
"""

import socket
import sys

def send_fc_command(host, port, command):
    """Send command to fc_shell RPC server and return response"""
    try:
        sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        sock.settimeout(30)
        sock.connect((host, port))
        
        # Send command
        sock.sendall(f"{command}\n".encode('utf-8'))
        
        # Receive response
        response = b""
        sock.settimeout(5)
        while True:
            try:
                chunk = sock.recv(8192)
                if not chunk:
                    break
                response += chunk
            except socket.timeout:
                break
        
        sock.close()
        return response.decode('utf-8', errors='ignore').strip()
    except Exception as e:
        return f"Error: {e}"

def main():
    HOST = "10.117.140.187"
    PORT = 8889
    
    print("=" * 70)
    print("Querying fc_shell for Top 5 R2R (Register-to-Register) Paths")
    print("=" * 70)
    print(f"RPC Server: {HOST}:{PORT}\n")
    
    # Command to get top 5 R2R timing paths
    timing_cmd = """report_timing -from [all_registers] -to [all_registers] -max_paths 5 -path_type full_clock -delay_type max -nosplit"""
    
    print("Sending command:")
    print(f"  {timing_cmd}\n")
    print("-" * 70)
    
    response = send_fc_command(HOST, PORT, timing_cmd)
    
    if response:
        print(response)
    else:
        print("No response received")
    
    print("-" * 70)
    print("\nQuery complete")

if __name__ == "__main__":
    main()
