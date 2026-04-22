# Partition Tags Timestamp Checker

## Overview
These scripts check the ARWCBBA0LATEST and ARWCBBA0_CR_LATEST tags timestamp for finish and sta_primetime bundles across multiple partitions in the ARC archive.

## Files
- **check_partition_tags_timestamp.csh** - C Shell version
- **check_partition_tags_timestamp.py** - Python version (recommended)

## Partitions Checked (63 total)
The scripts check the following partitions:
- par_base_* partitions (29)
- par_ccf_* partitions (15)
- par_compute_* partitions (2)
- pard2d4* partitions (4)
- cbb_* partitions (13)

## What the Scripts Do

For each partition, the scripts check:
1. **finish/ARWCBBA0_CR_LATEST** - Tag and timestamp
2. **finish/ARWCBBA0LATEST** - Tag and timestamp
3. **sta_primetime/ARWCBBA0_CR_LATEST** - Tag and timestamp
4. **sta_primetime/ARWCBBA0LATEST** - Tag and timestamp

## Timestamp Comparisons

The scripts also perform the following timestamp comparisons:
- **sta_primetime LATEST vs finish LATEST** - Is STA newer than FINISH?
- **sta_primetime CR_LATEST vs finish CR_LATEST** - Is STA CR newer than FINISH CR?
- **sta_primetime CR_LATEST vs finish LATEST** - Is STA CR newer than FINISH LATEST?

Time differences are reported in seconds (positive = sta_primetime is newer)

## Output Files

### CSV Report
Location: `/tmp/partition_tags_timestamp_report.csv`

Contains:
- Partition name
- finish bundle: CR_LATEST tag, timestamp, datetime
- finish bundle: LATEST tag, timestamp, datetime
- sta_primetime bundle: CR_LATEST tag, timestamp, datetime
- sta_primetime bundle: LATEST tag, timestamp, datetime
- Comparison flags (whether CR_LATEST == LATEST for each bundle)
- Status (OK/INCOMPLETE)

### Log File
Location: `/tmp/partition_tags_timestamp.log`

Contains:
- List of partitions with missing files
- Details of what files are missing

## Usage

### C Shell Version
```csh
./check_partition_tags_timestamp.csh
```

### Python Version (Recommended)
```bash
./check_partition_tags_timestamp.py
```

or

```bash
python3 check_partition_tags_timestamp.py
```

## Viewing Results

### View CSV directly:
```bash
cat /tmp/partition_tags_timestamp_report.csv
```

### View CSV in formatted table:
```bash
column -t -s, /tmp/partition_tags_timestamp_report.csv | less -S
```

### View log file:
```bash
cat /tmp/partition_tags_timestamp.log
```

### Filter incomplete partitions:
```bash
grep "INCOMPLETE" /tmp/partition_tags_timestamp_report.csv
```

### Filter partitions where tags don't match:
```bash
grep ",NO," /tmp/partition_tags_timestamp_report.csv
```

### Filter partitions where sta_primetime is newer than finish:
```bash
# STA LATEST newer than finish LATEST
grep ",YES," /tmp/partition_tags_timestamp_report.csv | grep "sta_LATEST_newer_than_finish_LATEST"

# Show partitions where STA is NOT newer than finish
grep ",NO," /tmp/partition_tags_timestamp_report.csv | awk -F, '{if ($16 == "NO") print $1}'
```

### Get time differences for specific comparison:
```bash
# Show partitions with largest time differences (sta_primetime LATEST vs finish LATEST)
awk -F, 'NR>1 {print $1","$19}' /tmp/partition_tags_timestamp_report.csv | sort -t, -k2 -n | tail -20
```

## Output Columns Explained

| Column | Description |
|--------|-------------|
| partition | Partition name |
| finish_CR_tag | Symlink target for finish/ARWCBBA0_CR_LATEST |
| finish_CR_timestamp | Unix timestamp of finish/ARWCBBA0_CR_LATEST |
| finish_CR_datetime | Human-readable datetime (Python version only) |
| finish_LATEST_tag | Symlink target for finish/ARWCBBA0LATEST |
| finish_LATEST_timestamp | Unix timestamp of finish/ARWCBBA0LATEST |
| finish_LATEST_datetime | Human-readable datetime (Python version only) |
| sta_CR_tag | Symlink target for sta_primetime/ARWCBBA0_CR_LATEST |
| sta_CR_timestamp | Unix timestamp of sta_primetime/ARWCBBA0_CR_LATEST |
| sta_CR_datetime | Human-readable datetime (Python version only) |
| sta_LATEST_tag | Symlink target for sta_primetime/ARWCBBA0LATEST |
| sta_LATEST_timestamp | Unix timestamp of sta_primetime/ARWCBBA0LATEST |
| sta_LATEST_datetime | Human-readable datetime (Python version only) |
| finish_tags_equal | YES/NO - Do finish CR_LATEST and LATEST point to same tag? |
| sta_tags_equal | YES/NO - Do sta CR_LATEST and LATEST point to same tag? |
| sta_LATEST_newer_than_finish_LATEST | YES/NO/EQUAL - Is sta_primetime LATEST newer than finish LATEST? |
| sta_CR_newer_than_finish_CR | YES/NO/EQUAL - Is sta_primetime CR_LATEST newer than finish CR_LATEST? |
| sta_CR_newer_than_finish_LATEST | YES/NO/EQUAL - Is sta_primetime CR_LATEST newer than finish LATEST? |
| time_diff_sta_LATEST_vs_finish_LATEST_sec | Time difference in seconds (positive = sta newer) |
| time_diff_sta_CR_vs_finish_CR_sec | Time difference in seconds (positive = sta newer) |
| time_diff_sta_CR_vs_finish_LATEST_sec | Time difference in seconds (positive = sta newer) |
| status | OK or INCOMPLETE (if any files missing) |

## Examples

### Check specific partition manually:
```bash
# Check if files exist
ls -la /nfs/site/disks/xne_dmrd.arc.proj_archive/arc/par_base_ese_cfmia/finish/ARWCBBA0*
ls -la /nfs/site/disks/xne_dmrd.arc.proj_archive/arc/par_base_ese_cfmia/sta_primetime/ARWCBBA0*

# Get timestamp
stat -c %Y /nfs/site/disks/xne_dmrd.arc.proj_archive/arc/par_base_ese_cfmia/finish/ARWCBBA0_CR_LATEST
```

### Import CSV into Python for analysis:
```python
import pandas as pd
df = pd.read_csv('/tmp/partition_tags_timestamp_report.csv')

# Show incomplete partitions
print(df[df['status'] == 'INCOMPLETE'])

# Show partitions where tags don't match
print(df[df['finish_tags_equal'] == 'NO'])
print(df[df['sta_tags_equal'] == 'NO'])

# Compare timestamps
df['finish_time_diff'] = df['finish_LATEST_timestamp'] - df['finish_CR_timestamp']
print(df[['partition', 'finish_time_diff']].sort_values('finish_time_diff'))

# Show partitions where sta_primetime is newer than finish
print(df[df['sta_LATEST_newer_than_finish_LATEST'] == 'YES'])

# Show time differences
print(df[['partition', 'time_diff_sta_LATEST_vs_finish_LATEST_sec', 
          'time_diff_sta_CR_vs_finish_CR_sec']].sort_values('time_diff_sta_LATEST_vs_finish_LATEST_sec'))

# Convert time differences to hours
df['hours_diff_sta_finish'] = df['time_diff_sta_LATEST_vs_finish_LATEST_sec'] / 3600
print(df[['partition', 'hours_diff_sta_finish']].sort_values('hours_diff_sta_finish'))
```

## Differences Between Scripts

### C Shell Version
- Native to the environment
- Simpler output (Unix timestamps only)
- Faster execution

### Python Version
- More readable output (includes datetime strings)
- Better error handling
- Easier to extend/modify
- More portable

## Troubleshooting

### Permission denied
Make sure scripts are executable:
```bash
chmod +x check_partition_tags_timestamp.csh
chmod +x check_partition_tags_timestamp.py
```

### Python version not found
Use Python 3:
```bash
python3 check_partition_tags_timestamp.py
```

### ARC path not accessible
Check if you have access to:
```bash
ls /nfs/site/disks/xne_dmrd.arc.proj_archive/arc/
```

## Notes
- The scripts check 63 partitions total
- Processing time: ~1-2 minutes depending on NFS performance
- Symlinks are checked, not the actual archive files
- Timestamps are in Unix epoch format (seconds since 1970-01-01)

## Related Scripts
- `get_latest_tag.csh` - Similar functionality with email reporting
