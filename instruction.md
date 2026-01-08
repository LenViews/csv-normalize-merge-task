# Implement CSV CLI for Missing-Value Normalization, Composite-Key Merge, Deduplication, and JSON Reporting

## Task Description

Create a Python command-line tool at `/app/csv_normalizer.py` that processes multiple CSV files with inconsistent data, normalizes missing values, merges them on composite keys, deduplicates records, and generates comprehensive reports.

## What Your Tool Must Do

### 1. Directory Scanning and CSV Processing
- Accept a directory path containing one or more CSV files
- Process all `.csv` files in the directory (case-insensitive: .csv and .CSV)
- Handle files with different schemas (different columns)
- Support UTF-8 and UTF-8 with BOM encoding
- Detect CSV dialect (comma, tab, semicolon delimiters)

### 2. Missing Value Normalization
Your tool must identify and normalize multiple missing value markers:

**Common missing value markers to handle:**
- Empty strings: `""`
- Various representations: `"NA"`, `"N/A"`, `"null"`, `"NULL"`, `"?"`, `"-"`, `"NaN"`, `"nan"`, `"None"`, `"none"`
- Numerical placeholders: `999`, `-1`, `-999`
- Whitespace-only strings: `" "`, `"\t"`, `"\n"`

**Normalization rules:**
- Convert all missing value markers to a standardized representation (configurable)
- Default normalization: empty string `""`
- Allow user to specify custom normalization value via `--normalize-to`

### 3. Composite Key Merging
- Accept user-specified key columns (minimum 1, support 2 or more for composite keys)
- Merge all CSV files using the specified keys as join identifiers
- Handle different merge strategies (inner, outer, left, right)
- Default merge: outer join (preserve all records from all files)
- Handle missing columns in some files (fill with normalized missing value)

### 4. Duplicate Detection and Handling
- Detect duplicate records **across all sources** (not just within files)
- Identify duplicates based on specified keys
- Provide duplicate detection options:
  - Exact duplicates (all columns match)
  - Fuzzy duplicates (configurable similarity threshold via `--duplicate-threshold`)
- Generate duplicate report with identifiers

### 5. Output Requirements

**A. Deduplicated Merged CSV**
- Output a single CSV file with all unique records
- Remove duplicates based on composite key (keep first occurrence)
- Preserve all columns from all input files
- Use standardized missing value representation
- Include source file information as an additional column named `_source_file`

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
   - Columns with >50% missing values (flagged as "high")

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

Your tool MUST support these arguments:

**Required Arguments:**
- `input_dir` - Directory containing CSV files (positional)
- `output_dir` - Directory for output files (positional)
- `--keys` or `-k` - Key columns (minimum 1 required, space-separated)
  Example: `--keys customer_id` or `--keys customer_id order_date`

**Optional Arguments:**
- `--missing-markers` or `-m` - Custom missing value markers (comma-separated)
  Example: `--missing-markers NA,?,NULL,-`
- `--normalize-to` or `-n` - Value to normalize missing data to (default: "")
  Example: `--normalize-to MISSING`
- `--merge-strategy` or `-s` - Merge strategy: inner, outer, left, right (default: outer)
  Example: `--merge-strategy inner`
- `--duplicate-threshold` or `-t` - Similarity threshold for fuzzy duplicates (0.0-1.0, default: 1.0)
  Example: `--duplicate-threshold 0.8`
- `--encoding` or `-e` - File encoding (default: auto-detect)
  Example: `--encoding utf-8`
- `--verbose` or `-v` - Verbose output with progress details
- `--help` - Show help message

### 7. Output File Naming Convention

Your tool MUST output files with these EXACT names:

- `merged_deduplicated.csv` - The deduplicated merged dataset
- `merged_report.json` - The comprehensive JSON report
- `merged_missing_summary.csv` - Missing values summary (if applicable)
- `merged_duplicates.csv` - Duplicates list (if applicable)

### 8. Shebang Requirement

Your Python script MUST start with `#!/usr/bin/env python3`

### 9. Key Requirements

Your tool MUST accept user-specified key columns. The tool:
- MUST work with at least 1 key column
- SHOULD support 2 or more columns to form true composite keys
- MUST handle the case where user provides only 1 key (for simpler merges)
- MUST handle the case where user provides 2+ keys (for true composite merges)

### 10. Example Usage

```bash
# Basic usage with single key
python /app/csv_normalizer.py /input/csvs /output/results --keys customer_id

# Basic usage with composite keys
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
 ``` 

### 11. Technical Requirements

**File location:** Must be at `/app/csv_normalizer.py`

**Shebang:** First line must be `#!/usr/bin/env python3`

**Libraries allowed:**
- Required: pandas, numpy
- Recommended: chardet (encoding detection), python-levenshtein (fuzzy matching)
- Standard library: argparse, json, csv, pathlib, sys, os

**Error handling:**
- Handle empty directories gracefully
- Handle non-CSV files in directory
- Handle missing key columns
- Handle encoding errors
- Handle memory errors with large files

**Performance requirements:**
- Process up to 100 CSV files
- Handle files up to 100MB each
- Complete within 10 minutes for typical datasets

**Memory limit:** 2GB maximum

### 12. Success Criteria

Your implementation passes if:
- All CSV files in directory are processed correctly
- Missing values are properly normalized
- Files are merged correctly on specified keys
- Duplicates are accurately detected and reported
- All output files are generated with correct format
- JSON report contains all required analysis
- Command-line arguments work as specified
- Error cases are handled gracefully
- All automated tests pass

### 13. Test Data Characteristics

Your solution will be tested with:
- CSV files with different missing value markers
- Files with different schemas (some columns missing)
- Files with duplicate records across sources
- Large datasets requiring efficient processing
- Edge cases: empty files, single column files
- Different encodings and delimiters
- UTF-8 with BOM files

### 14. Constraints
- Time limit: 10 minutes execution
- Memory: 2GB maximum
- Must run in provided Docker environment
- No internet access during execution

### 15. Exact JSON Report Schema

The JSON report MUST follow this EXACT structure with these EXACT field names:

```json
{
  "processing_summary": {
    "timestamp": "ISO8601 timestamp string (e.g., '2023-01-01T12:00:00')",
    "input_files_processed": integer,
    "composite_keys_used": ["list", "of", "key", "names"],
    "total_records_before_merge": integer,
    "total_records_after_merge": integer,
    "records_after_deduplication": integer,
    "duplicates_removed": integer
  },
  "missing_value_analysis": {
    "column_name_1": {
      "missing_count": integer,
      "missing_percentage": float,
      "data_type": "string (e.g., 'int64', 'float64', 'object')",
      "unique_values": integer,
      "original_markers_found": ["list", "of", "found", "markers"],
      "missing_percentage_category": "low/medium/high"
    }
  },
  "duplicate_report": {
    "total_duplicate_groups": integer,
    "total_duplicate_records": integer,
    "duplicate_details": [
      {
        "key_values": {"key1": "value1", "key2": "value2"},
        "record_count": integer,
        "source_files": ["file1.csv", "file2.csv"]
      }
    ]
  },
  "schema_analysis": {
    "total_columns_found": integer,
    "columns_common_to_all_files": ["list", "of", "common", "columns"],
    "unique_columns_per_file": {
      "filename1.csv": ["unique", "column1", "unique", "column2"]
    },
    "data_type_distribution": {
      "int64": integer_count,
      "float64": integer_count,
      "object": integer_count
    }
  },
  "file_statistics": [
    {
      "file": "filename.csv",
      "total_rows": integer,
      "total_columns": integer,
      "missing_by_column": {
        "column1": integer_count
      }
    }
  ]
}
```

### 16. Additional Output Files

Your tool MUST generate these additional CSV files when applicable:

**`merged_missing_summary.csv`** (if there are missing values):
- Must contain columns: `column`, `missing_count`, `missing_percentage`, `data_type`, `unique_values`
- One row per column with missing values

**`merged_duplicates.csv`** (if duplicates are found):
- Must contain columns: `composite_key`, `key_value`, `duplicate_count`, `source_files`
- One row per duplicate key value

### 17. Testing Requirements

Your implementation will be tested with:
- Basic functionality tests (file existence, shebang, help command)
- CSV merge tests with single and composite keys
- Missing value normalization tests
- Duplicate detection tests
- Encoding and delimiter detection tests
- Merge strategy tests (inner, outer, left, right)
- JSON report schema validation tests
- Error handling tests

### 18. Implementation Hints
- Use `pandas.read_csv()` with `encoding='utf-8-sig'` to handle UTF-8 BOM
- Use `pandas.read_csv()` with `sep=None` for automatic delimiter detection
- Use `pandas.merge()` with `how=` parameter for different merge strategies
- Use `pandas.DataFrame.duplicated()` for duplicate detection
- Use `chardet.detect()` for encoding detection
- Use `argparse` for command-line argument parsing
- Use `json.dump()` with `indent=2` for pretty JSON output

### 19. Common Pitfalls to Avoid
- Not handling case-insensitive file extensions (.csv and .CSV)
- Not adding `_source_file` column to identify source files
- Not handling different delimiters (comma, tab, semicolon)
- Not properly escaping special characters in JSON
- Not handling empty input directories gracefully
- Not validating that specified key columns exist in files
- Not providing clear error messages for users

### 20. Submission Checklist
- [ ] All behavior checked in the tests is described in this instruction
- [ ] All behavior described in this instruction is checked in the tests
- [ ] My test cases have informative docstrings
- [ ] It is hard for the agent to cheat on my task
- [ ] My task.toml was written by a human
- [ ] My solution/solve.sh was written by a human (with minimal help from a language model)
- [ ] The exact JSON schema is described in this instruction
- [ ] External dependencies are pinned to ensure reproducibility
- [ ] Test dependencies are installed at test time, not in Docker build
- [ ] I formatted and linked the task (Ruff)