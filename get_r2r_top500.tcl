## Script to dump top 500 R2R timing paths (summary + grouped analysis)
## Source this in fc_shell: source get_r2r_top500.tcl

set outdir "/nfs/site/disks/zsc14.xne_rrfd.sd.004/vprasadp/GITHUB"

puts "INFO: Generating top 500 R2R summary report..."
redirect ${outdir}/r2r_top500_summary.rpt {
  report_timing -max_paths 500 -slack_lesser_than 0 -path_type summary -nosplit \
    -significant_digits 4
}
puts "INFO: Summary report done."

puts "INFO: Generating top 500 R2R endpoint-only report..."
redirect ${outdir}/r2r_top500_endpoint.rpt {
  report_timing -max_paths 500 -slack_lesser_than 0 -path_type end -nosplit \
    -significant_digits 4
}
puts "INFO: Endpoint report done."

puts "INFO: Generating QoR summary..."
redirect ${outdir}/r2r_top500_qor.rpt {
  report_qor -nosplit
}
puts "INFO: QoR report done."

puts "INFO: Generating path group summary..."
redirect ${outdir}/r2r_top500_groups.rpt {
  report_timing -max_paths 500 -slack_lesser_than 0 -path_type summary -nosplit \
    -group_count 50 -significant_digits 4
}
puts "INFO: Group report done."

puts "INFO: All reports generated in ${outdir}/"
puts "Files: r2r_top500_summary.rpt, r2r_top500_endpoint.rpt, r2r_top500_qor.rpt, r2r_top500_groups.rpt"
