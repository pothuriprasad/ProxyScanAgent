#!/bin/tcsh
# FC Shell RPC Connection Helper
# Usage: source this file or run it directly

set RPC_HOST = "10.117.140.187"
set RPC_PORT = 8889

echo "===================================="
echo "FC Shell RPC Connection Helper"
echo "===================================="
echo "Host: $RPC_HOST"
echo "Port: $RPC_PORT"
echo "Language: Tcl"
echo ""
echo "To connect, use one of these methods:"
echo ""
echo "Method 1 - Direct netcat test:"
echo "  nc -zv $RPC_HOST $RPC_PORT"
echo ""
echo "Method 2 - From Tcl shell:"
echo "  remote_execute -host $RPC_HOST -port $RPC_PORT -command \"pwd\""
echo ""
echo "Method 3 - Launch fc_shell with RPC client:"
echo "  fc_shell -no_gui"
echo "  Then in fc_shell:"
echo "    remote_execute -host $RPC_HOST -port $RPC_PORT -command \"get_app_var synopsys_program_name\""
echo ""
echo "Method 4 - Python socket connection:"
cat << 'PYEOF'
  python3 << 'EOF'
import socket
import sys

host = "10.117.140.187"
port = 8889

try:
    sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    sock.settimeout(5)
    result = sock.connect_ex((host, port))
    if result == 0:
        print(f"✓ Connection successful to {host}:{port}")
        print(f"Sending test command...")
        sock.send(b"echo 'test'\n")
        response = sock.recv(1024)
        print(f"Response: {response.decode('utf-8', errors='ignore')}")
    else:
        print(f"✗ Connection failed to {host}:{port}")
    sock.close()
except Exception as e:
    print(f"Error: {e}")
EOF
PYEOF
echo ""
echo "===================================="
