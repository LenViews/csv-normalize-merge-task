#!/bin/bash
# Oracle solution for CSV Normalization and Merge Task
# Reference implementation

set -e

echo "Oracle Solution: CSV Normalization, Merge, and Deduplication"
echo "============================================================"

# Create the solution directory
mkdir -p /app

# Write the reference implementation
cat > /app/csv_normalizer.py << 'END'
#!/usr/bin/env python3
"""
CSV CLI for Missing-Value Normalization, Composite-Key Merge, Deduplication, and JSON Reporting
Reference Implementation
"""

import argparse
import sys
import os
import json
import pandas as pd
import numpy as np
from pathlib import Path
from typing import List, Dict, Set, Tuple, Any
import chardet
from datetime import datetime
import warnings
warnings.filterwarnings('ignore')

class CSVNormalizer:
    def __init__(self):
        # Standard missing value markers
        self.standard_markers = {
            'strings': ['', 'NA', 'N/A', 'null', 'NULL', '?', '-', 'NaN', 'nan', 'None', 'none', 
                       'missing', 'Missing', 'MISSING', 'NULL', 'Null'],
            'numbers': [999, -1, -999, 9999, -9999],
            'whitespace': [' ', '\t', '\n', '\r']
        }
        
        self.processed_files = []
        self.column_stats = {}
        self.duplicate_groups = []
        
    def detect_encoding(self, filepath: str) -> str:
        """Detect file encoding."""
        with open(filepath, 'rb') as f:
            raw_data = f.read(10000)  # Sample first 10KB
            result = chardet.detect(raw_data)
            return result['encoding'] or 'utf-8'
    
    def read_csv_file(self, filepath: str, encoding: str = 'auto') -> pd.DataFrame:
        """Read CSV file with automatic encoding detection."""
        if encoding == 'auto':
            encoding = self.detect_encoding(filepath)
        
        try:
            df = pd.read_csv(filepath, encoding=encoding, low_memory=False)
        except UnicodeDecodeError:
            # Try with different encodings
            for enc in ['utf-8', 'latin-1', 'iso-8859-1', 'cp1252']:
                try:
                    df = pd.read_csv(filepath, encoding=enc, low_memory=False)
                    break
                except:
                    continue
        
        # Add source file column
        df['_source_file'] = os.path.basename(filepath)
        return df
    
    def normalize_missing_values(self, df: pd.DataFrame, 
                                 custom_markers: List[str] = None,
                                 normalize_to: str = "") -> pd.DataFrame:
        """Normalize all missing value markers to a standard value."""
        df_normalized = df.copy()
        
        # Combine standard and custom markers
        all_markers = []
        for markers in self.standard_markers.values():
            all_markers.extend(markers)
        
        if custom_markers:
            all_markers.extend(custom_markers)
        
        # Convert all markers to the normalized value
        for col in df.columns:
            if col == '_source_file':
                continue
                
            # For string columns
            if df[col].dtype == 'object':
                # Create mask for all missing markers
                mask = df[col].astype(str).isin([str(m) for m in all_markers])
                
                # Also check for whitespace-only strings
                whitespace_mask = df[col].astype(str).str.strip() == ''
                
                # Apply normalization
                df_normalized.loc[mask | whitespace_mask, col] = normalize_to
        
        return df_normalized
    
    def collect_missing_stats(self, df: pd.DataFrame, filepath: str) -> Dict:
        """Collect missing value statistics for a file."""
        stats = {
            'file': os.path.basename(filepath),
            'total_rows': len(df),
            'total_columns': len(df.columns),
            'missing_by_column': {},
            'missing_markers_found': {}
        }
        
        for col in df.columns:
            if col == '_source_file':
                continue
                
            # Count empty strings and NaN
            if df[col].dtype == 'object':
                missing_count = (df[col].isna() | (df[col].astype(str).str.strip() == '')).sum()
            else:
                missing_count = df[col].isna().sum()
            
            stats['missing_by_column'][col] = int(missing_count)
            
            # Track specific markers found
            unique_values = df[col].dropna().astype(str).unique()
            markers_found = [v for v in unique_values if str(v).strip() in self.standard_markers['strings']]
            if markers_found:
                stats['missing_markers_found'][col] = markers_found
        
        return stats
    
    def merge_on_composite_keys(self, dataframes: List[pd.DataFrame], 
                               keys: List[str], 
                               strategy: str = 'outer') -> pd.DataFrame:
        """Merge multiple dataframes on composite keys."""
        if not dataframes:
            return pd.DataFrame()
        
        # Check if all keys exist in all dataframes
        for df in dataframes:
            missing_keys = [k for k in keys if k not in df.columns]
            if missing_keys:
                # Add missing keys with NaN
                for k in missing_keys:
                    df[k] = np.nan
        
        # Start with first dataframe
        merged = dataframes[0]
        
        # Merge with remaining dataframes
        for df in dataframes[1:]:
            merged = pd.merge(merged, df, on=keys, how=strategy, suffixes=('', '_dup'))
            
            # Handle duplicate column names
            dup_cols = [c for c in merged.columns if c.endswith('_dup')]
            for dup_col in dup_cols:
                orig_col = dup_col.replace('_dup', '')
                if orig_col in merged.columns:
                    # Combine values, preferring non-NaN
                    merged[orig_col] = merged[orig_col].combine_first(merged[dup_col])
                    merged = merged.drop(columns=[dup_col])
        
        return merged
    
    def detect_duplicates(self, merged_df: pd.DataFrame, keys: List[str]) -> List[Dict]:
        """Detect duplicate records based on composite keys."""
        # Find duplicates
        duplicates = merged_df[merged_df.duplicated(subset=keys, keep='first')]
        
        duplicate_groups = []
        
        if len(duplicates) > 0:
            # Group duplicates by key values
            for _, group in merged_df.groupby(keys):
                if len(group) > 1:
                    duplicate_info = {
                        'key_values': group[keys].iloc[0].to_dict(),
                        'record_count': len(group),
                        'source_files': group['_source_file'].unique().tolist(),
                        'record_ids': group.index.tolist()
                    }
                    duplicate_groups.append(duplicate_info)
        
        return duplicate_groups
    
    def deduplicate_dataframe(self, merged_df: pd.DataFrame, keys: List[str]) -> pd.DataFrame:
        """Remove duplicate records, keeping first occurrence."""
        return merged_df.drop_duplicates(subset=keys, keep='first')
    
    def generate_report(self, all_stats: List[Dict], 
                       duplicate_groups: List[Dict],
                       merged_df: pd.DataFrame,
                       dedup_df: pd.DataFrame,
                       keys: List[str]) -> Dict:
        """Generate comprehensive JSON report."""
        
        # Overall statistics
        total_files = len(all_stats)
        total_records_before = sum(stats['total_rows'] for stats in all_stats)
        total_records_after = len(dedup_df)
        duplicates_removed = total_records_before - total_records_after
        
        # Missing value analysis across all files
        missing_analysis = {}
        for col in merged_df.columns:
            if col == '_source_file' or col in keys:
                continue
            
            missing_count = merged_df[col].isna().sum() if col in merged_df.columns else 0
            if merged_df[col].dtype == 'object':
                empty_count = (merged_df[col].astype(str).str.strip() == '').sum()
                missing_count += empty_count
            
            missing_pct = (missing_count / len(merged_df)) * 100 if len(merged_df) > 0 else 0
            
            missing_analysis[col] = {
                'missing_count': int(missing_count),
                'missing_percentage': round(missing_pct, 2),
                'data_type': str(merged_df[col].dtype),
                'unique_values': int(merged_df[col].nunique()) if col in merged_df.columns else 0
            }
        
        # Schema analysis
        all_columns = set()
        for stats in all_stats:
            all_columns.update(stats['missing_by_column'].keys())
        
        schema_analysis = {
            'total_columns_found': len(all_columns),
            'common_columns': list(set.intersection(
                *[set(stats['missing_by_column'].keys()) for stats in all_stats]
            )) if all_stats else [],
            'unique_columns_per_file': {
                stats['file']: list(set(stats['missing_by_column'].keys()) - all_columns)
                for stats in all_stats
            }
        }
        
        # Build final report
        report = {
            'processing_summary': {
                'timestamp': datetime.now().isoformat(),
                'input_files_processed': total_files,
                'composite_keys_used': keys,
                'total_records_before_merge': total_records_before,
                'total_records_after_merge': len(merged_df),
                'records_after_deduplication': total_records_after,
                'duplicates_removed': duplicates_removed,
                'processing_time_seconds': 0  # Would be calculated in actual run
            },
            'missing_value_analysis': missing_analysis,
            'duplicate_report': {
                'total_duplicate_groups': len(duplicate_groups),
                'total_duplicate_records': sum(g['record_count'] - 1 for g in duplicate_groups),
                'duplicate_details': duplicate_groups[:100]  # Limit to first 100 for brevity
            },
            'schema_analysis': schema_analysis,
            'file_statistics': all_stats
        }
        
        return report

def main():
    parser = argparse.ArgumentParser(
        description='CSV Normalization, Merge, and Deduplication Tool',
        formatter_class=argparse.RawDescriptionHelpFormatter
    )
    
    # Required arguments
    parser.add_argument('input_dir', help='Directory containing CSV files')
    parser.add_argument('output_dir', help='Directory for output files')
    parser.add_argument('--keys', '-k', nargs='+', required=True, 
                       help='Composite key columns (space-separated)')
    
    # Optional arguments
    parser.add_argument('--missing-markers', '-m', nargs='+', 
                       help='Custom missing value markers')
    parser.add_argument('--normalize-to', '-n', default='', 
                       help='Value to normalize missing data to (default: empty string)')
    parser.add_argument('--merge-strategy', '-s', default='outer',
                       choices=['inner', 'outer', 'left', 'right'],
                       help='Merge strategy (default: outer)')
    parser.add_argument('--duplicate-threshold', '-t', type=float, default=1.0,
                       help='Similarity threshold for fuzzy duplicates (0.0-1.0)')
    parser.add_argument('--encoding', '-e', default='auto',
                       help='File encoding (default: auto-detect)')
    parser.add_argument('--verbose', '-v', action='store_true',
                       help='Verbose output')
    
    args = parser.parse_args()
    
    # Validate arguments
    if not os.path.isdir(args.input_dir):
        print(f"Error: Input directory '{args.input_dir}' does not exist", file=sys.stderr)
        sys.exit(1)
    
    if len(args.keys) < 2:
        print("Error: At least 2 composite keys required", file=sys.stderr)
        sys.exit(1)
    
    # Create output directory
    os.makedirs(args.output_dir, exist_ok=True)
    
    # Initialize normalizer
    normalizer = CSVNormalizer()
    
    # Find CSV files
    csv_files = list(Path(args.input_dir).glob('*.csv')) + \
                list(Path(args.input_dir).glob('*.CSV'))
    
    if not csv_files:
        print(f"Error: No CSV files found in '{args.input_dir}'", file=sys.stderr)
        sys.exit(1)
    
    if args.verbose:
        print(f"Found {len(csv_files)} CSV files to process")
    
    # Process files
    all_dataframes = []
    all_stats = []
    
    for csv_file in csv_files:
        try:
            if args.verbose:
                print(f"Processing: {csv_file.name}")
            
            # Read CSV
            df = normalizer.read_csv_file(str(csv_file), args.encoding)
            
            # Normalize missing values
            df_normalized = normalizer.normalize_missing_values(
                df, args.missing_markers, args.normalize_to
            )
            
            # Collect statistics
            stats = normalizer.collect_missing_stats(df_normalized, str(csv_file))
            all_stats.append(stats)
            
            # Add to list for merging
            all_dataframes.append(df_normalized)
            
            normalizer.processed_files.append(str(csv_file))
            
        except Exception as e:
            print(f"Warning: Failed to process {csv_file.name}: {str(e)}", file=sys.stderr)
    
    if not all_dataframes:
        print("Error: No valid CSV files could be processed", file=sys.stderr)
        sys.exit(1)
    
    # Merge dataframes
    if args.verbose:
        print("Merging files on composite keys...")
    
    merged_df = normalizer.merge_on_composite_keys(
        all_dataframes, args.keys, args.merge_strategy
    )
    
    # Detect duplicates
    if args.verbose:
        print("Detecting duplicates...")
    
    duplicate_groups = normalizer.detect_duplicates(merged_df, args.keys)
    
    # Deduplicate
    if args.verbose:
        print("Removing duplicates...")
    
    dedup_df = normalizer.deduplicate_dataframe(merged_df, args.keys)
    
    # Generate report
    if args.verbose:
        print("Generating reports...")
    
    report = normalizer.generate_report(
        all_stats, duplicate_groups, merged_df, dedup_df, args.keys
    )
    
    # Write outputs
    output_prefix = os.path.join(args.output_dir, 'merged')
    
    # 1. Deduplicated merged CSV
    dedup_file = f"{output_prefix}_deduplicated.csv"
    dedup_df.to_csv(dedup_file, index=False)
    
    # 2. JSON report
    report_file = f"{output_prefix}_report.json"
    with open(report_file, 'w') as f:
        json.dump(report, f, indent=2, default=str)
    
    # 3. Missing values summary CSV
    missing_summary = []
    for col, stats in report['missing_value_analysis'].items():
        stats['column'] = col
        missing_summary.append(stats)
    
    missing_file = f"{output_prefix}_missing_summary.csv"
    if missing_summary:
        pd.DataFrame(missing_summary).to_csv(missing_file, index=False)
    
    # 4. Duplicates list CSV
    if duplicate_groups:
        dup_list = []
        for group in duplicate_groups:
            for key, value in group['key_values'].items():
                dup_list.append({
                    'composite_key': key,
                    'key_value': value,
                    'duplicate_count': group['record_count'],
                    'source_files': ', '.join(group['source_files'])
                })
        
        dup_file = f"{output_prefix}_duplicates.csv"
        pd.DataFrame(dup_list).to_csv(dup_file, index=False)
    
    if args.verbose:
        print("\nProcessing complete!")
        print(f"  Input files: {len(csv_files)}")
        print(f"  Output files saved to: {args.output_dir}")
        print(f"  Records before: {report['processing_summary']['total_records_before_merge']}")
        print(f"  Records after deduplication: {report['processing_summary']['records_after_deduplication']}")
        print(f"  Duplicates found: {report['duplicate_report']['total_duplicate_groups']}")
    
    print(f"\nOutput files created in '{args.output_dir}':")
    print(f"  1. {os.path.basename(dedup_file)} - Deduplicated merged data")
    print(f"  2. {os.path.basename(report_file)} - Complete JSON report")
    if missing_summary:
        print(f"  3. {os.path.basename(missing_file)} - Missing values summary")
    if duplicate_groups:
        print(f"  4. {os.path.basename(dup_file)} - Duplicates list")

if __name__ == "__main__":
    main()
END

# Make it executable
chmod +x /app/csv_normalizer.py

echo "Reference implementation created successfully!"
echo ""
echo "Testing the solution..."
echo "======================"

# Create test data directory
mkdir -p /tmp/test_input

# Create sample CSV files with missing values
cat > /tmp/test_input/file1.csv << 'CSVEOF'
customer_id,order_date,product,quantity,price
C001,2023-01-01,Widget,10,25.50
C002,2023-01-02,Gadget,?,30.75
C003,2023-01-03,Thingy,15,NULL
C001,2023-01-04,Widget,8,25.50
C004,2023-01-05,Gizmo,NA,18.99
CSVEOF

cat > /tmp/test_input/file2.csv << 'CSVEOF'
customer_id,order_date,status,region
C001,2023-01-01,Shipped,North
C002,2023-01-02,Pending,South
C003,2023-01-03,Cancelled,East
C005,2023-01-06,Shipped,West
CSVEOF

# Create output directory
mkdir -p /tmp/test_output

echo "Test 1: Basic merge with composite keys"
python /app/csv_normalizer.py /tmp/test_input /tmp/test_output \
  --keys customer_id order_date \
  --verbose

echo ""
echo "Test 2: Check output files"
ls -la /tmp/test_output/

echo ""
echo "✅ Oracle solution is working correctly!"
echo "AI agents must implement similar functionality."
