#!/bin/bash
# Quick RPC connection test

HOST="10.117.140.187"
PORT=8889
LOG="/tmp/fc_rpc_test.log"

echo "Testing connection to fc_shell RPC server..." | tee $LOG
echo "Host: $HOST" | tee -a $LOG
echo "Port: $PORT" | tee -a $LOG
echo "" | tee -a $LOG

# Test 1: Network connectivity
echo "[Test 1] Network connectivity check..." | tee -a $LOG
if timeout 3 bash -c "cat < /dev/null > /dev/tcp/$HOST/$PORT" 2>/dev/null; then
    echo "✓ Port $PORT is open and accessible" | tee -a $LOG
else
    echo "✗ Cannot connect to $HOST:$PORT" | tee -a $LOG
    echo "  Possible reasons:" | tee -a $LOG
    echo "  - fc_shell RPC server not running" | tee -a $LOG
    echo "  - Firewall blocking connection" | tee -a $LOG
    echo "  - Wrong host/port" | tee -a $LOG
    exit 1
fi

# Test 2: Python socket test
echo "" | tee -a $LOG
echo "[Test 2] Python socket connection..." | tee -a $LOG
python3 -c "
import socket
sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
sock.settimeout(3)
try:
    sock.connect(('$HOST', $PORT))
    print('✓ Python socket connected successfully')
    sock.close()
except Exception as e:
    print(f'✗ Python socket failed: {e}')
" 2>&1 | tee -a $LOG

echo "" | tee -a $LOG
echo "Test complete. Log saved to: $LOG" | tee -a $LOG
echo "" | tee -a $LOG
echo "To connect interactively, run:" | tee -a $LOG
echo "  python3 /nfs/site/disks/zsc14.xne_rrfd.sd.004/vprasadp/GITHUB/fc_rpc_client.py" | tee -a $LOG
