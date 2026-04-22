#!/usr/bin/env python3
"""
FC Shell RPC Connection Client
Connects to fc_shell RPC server and allows command execution
"""

import socket
import sys

class FCShellRPCClient:
    def __init__(self, host, port):
        self.host = host
        self.port = port
        self.sock = None
        
    def connect(self):
        """Establish connection to RPC server"""
        try:
            self.sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
            self.sock.settimeout(10)
            print(f"Connecting to fc_shell RPC server at {self.host}:{self.port}...")
            self.sock.connect((self.host, self.port))
            print(f"✓ Connected successfully!")
            return True
        except socket.timeout:
            print(f"✗ Connection timeout to {self.host}:{self.port}")
            return False
        except ConnectionRefusedError:
            print(f"✗ Connection refused to {self.host}:{self.port}")
            print("  Ensure fc_shell RPC server is running")
            return False
        except Exception as e:
            print(f"✗ Connection error: {e}")
            return False
    
    def send_command(self, command):
        """Send Tcl command to RPC server"""
        if not self.sock:
            print("Error: Not connected")
            return None
        
        try:
            # Send command with newline
            cmd_bytes = f"{command}\n".encode('utf-8')
            self.sock.sendall(cmd_bytes)
            
            # Receive response
            response = b""
            while True:
                chunk = self.sock.recv(4096)
                if not chunk:
                    break
                response += chunk
                if b'\n' in chunk:  # Simple termination check
                    break
            
            return response.decode('utf-8', errors='ignore').strip()
        except Exception as e:
            print(f"Error sending command: {e}")
            return None
    
    def close(self):
        """Close connection"""
        if self.sock:
            self.sock.close()
            print("Connection closed")

def main():
    # RPC server details
    HOST = "10.117.140.187"
    PORT = 8889
    
    # Create client
    client = FCShellRPCClient(HOST, PORT)
    
    # Connect
    if not client.connect():
        sys.exit(1)
    
    print("\n" + "="*50)
    print("FC Shell RPC Client - Interactive Mode")
    print("="*50)
    print("Enter Tcl commands (or 'quit' to exit)")
    print("Examples:")
    print("  get_app_var synopsys_program_name")
    print("  pwd")
    print("  get_db designs")
    print("="*50 + "\n")
    
    # Interactive loop
    try:
        while True:
            command = input("fc_shell> ").strip()
            
            if command.lower() in ['quit', 'exit', 'q']:
                break
            
            if not command:
                continue
            
            response = client.send_command(command)
            if response:
                print(f"{response}")
    
    except KeyboardInterrupt:
        print("\n\nInterrupted by user")
    finally:
        client.close()

if __name__ == "__main__":
    main()
