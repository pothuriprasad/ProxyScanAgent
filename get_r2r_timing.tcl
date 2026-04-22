# ============================================================================
# Get Top 5 R2R Timing Paths
# Script for fc_shell
# ============================================================================

puts "========================================="
puts "Starting R2R Timing Analysis..."
puts "========================================="

set output_file "/nfs/site/disks/zsc14.xne_rrfd.sd.004/vprasadp/GITHUB/r2r_top5_timing.rpt"
set current_blk [current_block]
set current_des [current_design]

puts "Current Block: [get_object_name $current_blk]"
puts "Current Design: $current_des"
puts ""

# Get timing summary first
puts "Getting timing summary..."
redirect $output_file {
    puts "# ============================================================================"
    puts "# Top 5 R2R (Register-to-Register) Timing Paths"
    puts "# Block: [get_object_name $current_blk]"
    puts "# Design: $current_des"
    puts "# Date: [date]"
    puts "# ============================================================================"
    puts ""
    
    # Report timing with register-to-register paths only
    report_timing \
        -path_type full_clock \
        -delay max \
        -max_paths 5 \
        -from [all_registers -data_pins] \
        -to [all_registers -data_pins] \
        -nosplit \
        -significant_digits 4 \
        -sort_by slack
    
    puts ""
    puts "# ============================================================================"
    puts "# Timing Summary"
    puts "# ============================================================================"
    report_qor -summary
}

puts ""
puts "========================================="
puts "✓ Timing report saved to:"
puts "  $output_file"
puts "========================================="
