# ============================================================================
# Interactive RPC Connection Script for fc_shell
# Paste this directly into your fc_shell session
# ============================================================================

puts ""
puts "========================================="
puts "Connecting to fc_shell RPC Server"
puts "========================================="
puts "Host: 10.117.140.187"
puts "Port: 8889"
puts "-----------------------------------------"

# Connection parameters
set rpc_host "10.117.140.187"
set rpc_port "8889"

# Attempt connection
puts "\[INFO\] Attempting RPC connection..."

if {[catch {
    remote_shell_command -server $rpc_host -port $rpc_port
} result]} {
    puts "\[ERROR\] Connection failed: $result"
    puts ""
    puts "Troubleshooting tips:"
    puts "  1. Verify the RPC server is running at $rpc_host:$rpc_port"
    puts "  2. Check network connectivity: ping $rpc_host"
    puts "  3. Ensure the port $rpc_port is not blocked by firewall"
    puts "  4. Confirm fc_shell RPC server was started with -rpc_port $rpc_port"
    puts ""
} else {
    puts "\[SUCCESS\] Connected to RPC server!"
    puts "Connection result: $result"
    puts ""
    puts "You can now execute commands on the remote fc_shell."
    puts "Example: echo \{Hello from RPC client\}"
    puts ""
}

puts "========================================="
puts ""
