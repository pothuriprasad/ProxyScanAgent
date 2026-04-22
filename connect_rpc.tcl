# Connect to fc_shell RPC server
# Host: 10.117.140.187
# Port: 8888
# Language: Tcl

puts "========================================="
puts "Connecting to fc_shell RPC server"
puts "Host: 10.117.140.187"
puts "Port: 8888"
puts "========================================="

# Set up RPC connection
set rpc_host "10.117.140.187"
set rpc_port "8888"

# Connect to the RPC server
if {[catch {
    set_host_options -submit_command "remote_shell_command" \
                     -rpc_server_host $rpc_host \
                     -rpc_server_port $rpc_port
} result]} {
    puts "\[ERROR\] Failed to connect: $result"
    puts "Trying alternative connection method..."
    
    # Alternative: Direct RPC connection
    if {[catch {
        remote_shell_command -server $rpc_host -port $rpc_port
    } result2]} {
        puts "\[ERROR\] Alternative connection failed: $result2"
        puts "\nTo connect manually, use:"
        puts "  remote_shell_command -server $rpc_host -port $rpc_port"
    } else {
        puts "\[SUCCESS\] Connected using remote_shell_command"
        puts "Result: $result2"
    }
} else {
    puts "\[SUCCESS\] RPC connection established"
    puts "You can now execute commands on the remote fc_shell server"
}

puts "========================================="
