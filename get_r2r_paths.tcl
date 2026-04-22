# Tcl script to connect to fc_shell RPC server and get top 5 R2R paths
# Usage: fc_shell -f this_script.tcl

set rpc_host "10.117.140.187"
set rpc_port 8889

puts "=========================================="
puts "Connecting to fc_shell RPC Server"
puts "Host: $rpc_host"
puts "Port: $rpc_port"
puts "=========================================="

# Execute remote command to get top 5 R2R paths
set timing_command {report_timing -from [all_registers] -to [all_registers] -max_paths 5 -path_type full_clock -delay_type max -nosplit}

puts "\nExecuting command:"
puts "  $timing_command"
puts "\n=========================================="
puts "Top 5 Register-to-Register Paths:"
puts "==========================================\n"

if {[catch {
    set result [remote_execute -host $rpc_host -port $rpc_port -command $timing_command]
    puts $result
} err]} {
    puts "ERROR: Failed to execute remote command"
    puts "Error message: $err"
    puts "\nTrying alternative command..."
    
    # Try simpler command
    if {[catch {
        set result2 [remote_execute -host $rpc_host -port $rpc_port -command "pwd"]
        puts "Connection test result: $result2"
    } err2]} {
        puts "Connection test also failed: $err2"
    }
}

puts "\n=========================================="
puts "Query complete"
puts "=========================================="
