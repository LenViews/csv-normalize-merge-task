# Implement CSV CLI for Missing-Value Normalization, Composite-Key Merge, Deduplication, and JSON Reporting

## Task Description

Create a Python command-line tool at `/app/csv_normalizer.py` that processes multiple CSV files with inconsistent data, normalizes missing values, merges them on composite keys, deduplicates records, and generates comprehensive reports.

## What This Tool Must Do

### 1. Directory Scanning and CSV Processing
- Accept a directory path containing one or more CSV files
- Process all `.csv` files in the directory (case-insensitive)
- Handle files with different schemas (different columns)
- Support UTF-8 and UTF-8 with BOM encoding
- Detect CSV dialect (comma, tab, semicolon delimiters)

### 2. Missing Value Normalization
This tool must identify and normalize multiple missing value markers:

**Common missing value markers to handle:**
- Empty strings: `""`
- Various representations: `"NA"`, `"N/A"`, `"null"`, `"NULL"`, `"?"`, `"-"`, `"NaN"`, `"nan"`, `"None"`, `"none"`
- Numerical placeholders: `999`, `-1`, `-999`
- Whitespace-only strings: `" "`, `"\t"`, `"\n"`

**Normalization rules:**
- Convert all missing value markers to a standardized representation (configurable)
- Default normalization: empty string `""`
- Allow user to specify custom normalization value

### 3. Composite Key Merging
- Accept user-specified composite key columns (2 or more columns)
- Merge all CSV files using the composite key as the join identifier
- Handle different merge strategies (inner, outer, left, right)
- Default merge: outer join (preserve all records from all files)
- Handle missing columns in some files (fill with normalized missing value)

### 4. Duplicate Detection and Handling
- Detect duplicate records **across all sources** (not just within files)
- Identify duplicates based on composite key
- Provide duplicate detection options:
  - Exact duplicates (all columns match)
  - Fuzzy duplicates (configurable similarity threshold)
- Generate duplicate report with identifiers

### 5. Output Requirements

**A. Deduplicated Merged CSV**
- Output a single CSV file with all unique records
- Remove duplicates based on composite key (keep first occurrence)
- Preserve all columns from all input files
- Use standardized missing value representation
- Include source file information as an additional column

**B. JSON Report with:**
1. **Processing Summary:**
   - Number of files processed
   - Total records read
   - Records after deduplication
   - Merge strategy used

2. **Missing Value Analysis (per column):**
   - Count of normalized missing values
   - Original missing value markers found
   - Percentage of missing values per column
   - Columns with >50% missing values (flagged)

3. **Duplicate Report:**
   - Number of duplicate groups found
   - List of composite key values for duplicates
   - Source files containing each duplicate
   - Record count per duplicate group

4. **Schema Analysis:**
   - Common columns across all files
   - Unique columns per file
   - Data type distribution per column

### 6. Command-Line Interface

This tool MUST support these arguments:

**Required Arguments:**
- `input_dir` - Directory containing CSV files (positional)
- `output_dir` - Directory for output files (positional)
- `--keys` or `-k` - Composite key columns (at least 2 required, space-separated)
  Example: `--keys customer_id order_date`

**Optional Arguments:**
- `--missing-markers` or `-m` - Custom missing value markers (comma-separated)
  Example: `--missing-markers NA,?,NULL,-`
- `--normalize-to` or `-n` - Value to normalize missing data to (default: "")
  Example: `--normalize-to MISSING`
- `--merge-strategy` or `-s` - Merge strategy: inner, outer, left, right (default: outer)
  Example: `--merge-strategy inner`
- `--duplicate-threshold` or `-t` - Similarity threshold for fuzzy duplicates (0.0-1.0)
  Example: `--duplicate-threshold 0.8`
- `--encoding` or `-e` - File encoding (default: auto-detect)
  Example: `--encoding utf-8`
- `--verbose` or `-v` - Verbose output with progress details
- `--help` - Show help message

### 7. Output File Naming Convention

This tool MUST output files with these EXACT names:

- `merged_deduplicated.csv` - The deduplicated merged dataset
- `merged_report.json` - The comprehensive JSON report
- `merged_missing_summary.csv` - Missing values summary (if applicable)
- `merged_duplicates.csv` - Duplicates list (if applicable)

### 8. Shebang Requirement

This Python script MUST start with `#!/usr/bin/env python3`

### 9. Minimum Composite Keys

This tool MUST accept at least 2 composite keys, but MAY also work with 1 key for simpler cases.

### 10. Example Usage

```bash
# Basic usage with composite key
python /app/csv_normalizer.py /input/csvs /output/results --keys customer_id email

# With custom missing markers and normalization
python /app/csv_normalizer.py /input/csvs /output/results \
  --keys user_id transaction_date \
  --missing-markers NA,NULL,?,missing \
  --normalize-to [NULL] \
  --merge-strategy inner

# With fuzzy duplicate detection
python /app/csv_normalizer.py /input/csvs /output/results \
  --keys patient_id visit_date \
  --duplicate-threshold 0.9 \
  --verbose

# Multiple composite keys
python /app/csv_normalizer.py /input/csvs /output/results \
  --keys first_name last_name date_of_birth
