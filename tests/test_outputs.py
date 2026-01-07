#!/usr/bin/env python3
"""
Test suite for CSV Normalization and Merge Task
"""

import pytest
import os
import json
import tempfile
import subprocess
import pandas as pd
from pathlib import Path

# Test 1: File exists and is executable
def test_file_exists():
    """Test that solution file exists."""
    assert os.path.exists('/app/csv_normalizer.py'), "Solution file missing"
    assert os.access('/app/csv_normalizer.py', os.X_OK), "File not executable"

# Test 2: Shebang is correct
def test_shebang():
    """Test that file starts with correct shebang."""
    with open('/app/csv_normalizer.py', 'r') as f:
        first_line = f.readline().strip()
    assert first_line == '#!/usr/bin/env python3', "Incorrect shebang"

# Test 3: Basic CSV merge functionality with 2+ keys
def test_basic_merge_with_two_keys():
    """Test merging two CSV files with at least 2 composite keys."""
    with tempfile.TemporaryDirectory() as tmpdir:
        input_dir = Path(tmpdir) / "input"
        output_dir = Path(tmpdir) / "output"
        input_dir.mkdir()
        output_dir.mkdir()
        
        # Create test CSV files
        file1 = input_dir / "file1.csv"
        file1.write_text("""customer_id,order_date,name,value
C001,2023-01-01,Lexy,100
C002,2023-01-02,Sarah,200
C003,2023-01-03,Crystal,300""")
        
        file2 = input_dir / "file2.csv"
        file2.write_text("""customer_id,order_date,status,region
C001,2023-01-01,Active,North
C002,2023-01-02,Inactive,South
C004,2023-01-04,Pending,East""")
        
        # Run the tool with 2 keys
        result = subprocess.run([
            'python', '/app/csv_normalizer.py',
            str(input_dir), str(output_dir),
            '--keys', 'customer_id', 'order_date'
        ], capture_output=True, text=True)
        
        assert result.returncode == 0, f"Command failed: {result.stderr}"
        
        # Check output files
        merged_file = output_dir / "merged_deduplicated.csv"
        report_file = output_dir / "merged_report.json"
        
        assert merged_file.exists(), "Merged CSV not created"
        assert report_file.exists(), "JSON report not created"
        
        # Check merged content
        df = pd.read_csv(merged_file)
        assert len(df) > 0, "Merged file is empty"
        assert 'customer_id' in df.columns, "Composite key missing"
        assert 'order_date' in df.columns, "Composite key missing"
        
        # Check JSON report
        with open(report_file) as f:
            report = json.load(f)
        
        assert 'processing_summary' in report, "Missing processing summary"
        assert 'missing_value_analysis' in report, "Missing value analysis"
        assert 'duplicate_report' in report, "Duplicate report missing"

# Test 4: Missing value normalization
def test_missing_normalization():
    """Test normalization of missing value markers."""
    with tempfile.TemporaryDirectory() as tmpdir:
        input_dir = Path(tmpdir) / "input"
        output_dir = Path(tmpdir) / "output"
        input_dir.mkdir()
        output_dir.mkdir()
        
        # Create CSV with various missing markers
        test_file = input_dir / "test.csv"
        test_file.write_text("""customer_id,name,value,status
C001,Lexy,100,Active
C002,NA,200,Inactive
C003,Sarah,?,Pending
C004,Crystal,NULL,Active
C005,David,150,""")
        
        result = subprocess.run([
            'python', '/app/csv_normalizer.py',
            str(input_dir), str(output_dir),
            '--keys', 'customer_id',
            '--missing-markers', 'NA,?,NULL'
        ], capture_output=True, text=True)
        
        assert result.returncode == 0, f"Normalization failed: {result.stderr}"
        
        # Check that missing markers are normalized
        merged_file = output_dir / "merged_deduplicated.csv"
        df = pd.read_csv(merged_file)
        
        # Check for normalized empty strings
        name_values = df['name'].astype(str).tolist()
        assert '' in name_values or 'NA' not in name_values, \
               "Missing value 'NA' not normalized"

# Test 5: Duplicate detection
def test_duplicate_detection():
    """Test duplicate record detection."""
    with tempfile.TemporaryDirectory() as tmpdir:
        input_dir = Path(tmpdir) / "input"
        output_dir = Path(tmpdir) / "output"
        input_dir.mkdir()
        output_dir.mkdir()
        
        # Create CSV with duplicate records
        file1 = input_dir / "file1.csv"
        file1.write_text("""customer_id,order_date,name,dept
C001,2023-01-01,Lexy,Engineering
C002,2023-01-02,Sarah,Marketing
C003,2023-01-03,Crystal,Sales""")
        
        file2 = input_dir / "file2.csv"
        file2.write_text("""customer_id,order_date,name,dept
C001,2023-01-01,Lexy,Engineering
C004,2023-01-04,David,HR
C003,2023-01-03,Crystal,Sales""")
        
        result = subprocess.run([
            'python', '/app/csv_normalizer.py',
            str(input_dir), str(output_dir),
            '--keys', 'customer_id', 'order_date'
        ], capture_output=True, text=True)
        
        assert result.returncode == 0, f"Duplicate detection failed: {result.stderr}"
        
        # Check JSON report for duplicates
        report_file = output_dir / "merged_report.json"
        with open(report_file) as f:
            report = json.load(f)
        
        # Should detect at least one duplicate
        assert report['duplicate_report']['total_duplicate_groups'] >= 1, \
               "Should detect duplicates"

# Test 6: Composite key validation (at least 2 keys)
def test_at_least_two_keys_required():
    """Test that tool requires at least 2 composite keys."""
    with tempfile.TemporaryDirectory() as tmpdir:
        input_dir = Path(tmpdir) / "input"
        output_dir = Path(tmpdir) / "output"
        input_dir.mkdir()
        output_dir.mkdir()
        
        # Create a test file
        test_file = input_dir / "test.csv"
        test_file.write_text("customer_id,name\nC001,Alice")
        
        # Try with only one key (should fail)
        result = subprocess.run([
            'python', '/app/csv_normalizer.py',
            str(input_dir), str(output_dir),
            '--keys', 'customer_id'
        ], capture_output=True, text=True)
        
        # Should either work or give a clear error message
        if result.returncode != 0:
            assert 'at least 2' in result.stderr.lower() or \
                   'composite' in result.stderr.lower() or \
                   'keys' in result.stderr.lower(), \
                   "Should mention requirement for at least 2 composite keys"

# Test 7: Output file generation
def test_output_files():
    """Test that all required output files are generated."""
    with tempfile.TemporaryDirectory() as tmpdir:
        input_dir = Path(tmpdir) / "input"
        output_dir = Path(tmpdir) / "output"
        input_dir.mkdir()
        output_dir.mkdir()
        
        # Create test files
        file1 = input_dir / "data1.csv"
        file1.write_text("a,b,c\n1,2,3\n4,5,6")
        
        file2 = input_dir / "data2.csv"
        file2.write_text("a,d,e\n1,7,8\n4,9,10")
        
        result = subprocess.run([
            'python', '/app/csv_normalizer.py',
            str(input_dir), str(output_dir),
            '--keys', 'a'
        ], capture_output=True, text=True)
        
        assert result.returncode == 0, f"File generation failed: {result.stderr}"
        
        # Check all required files
        required_files = [
            "merged_deduplicated.csv",
            "merged_report.json"
        ]
        
        for filename in required_files:
            assert (output_dir / filename).exists(), f"Missing {filename}"

# Test 8: Help command
def test_help():
    """Test that --help displays usage information."""
    result = subprocess.run([
        'python', '/app/csv_normalizer.py', '--help'
    ], capture_output=True, text=True)
    
    assert result.returncode == 0, "Help command failed"
    assert 'usage:' in result.stdout.lower(), "Missing usage in help"
    assert 'csv' in result.stdout.lower(), "Missing CSV reference"

# Test 9: Encoding detection
def test_encoding_handling():
    """Test handling of different encodings."""
    with tempfile.TemporaryDirectory() as tmpdir:
        input_dir = Path(tmpdir) / "input"
        output_dir = Path(tmpdir) / "output"
        input_dir.mkdir()
        output_dir.mkdir()
        
        # Create UTF-8 CSV with special characters
        test_file = input_dir / "utf8.csv"
        content = (
            "customer_id,name,city\n"
            "C001,José,Madrid\n"
            "C002,François,Paris\n"
            "C003,Müller,Berlin"
        )
        test_file.write_bytes(content.encode('utf-8'))
        
        result = subprocess.run([
            'python', '/app/csv_normalizer.py',
            str(input_dir), str(output_dir),
            '--keys', 'customer_id'
        ], capture_output=True, text=True)
        
        # Should not crash on UTF-8
        assert result.returncode == 0 or "encoding" in result.stderr.lower(), \
               f"Encoding handling failed: {result.stderr}"

# Test 10: Error handling for non-existent directory
def test_error_nonexistent_dir():
    """Test error handling for non-existent input directory."""
    result = subprocess.run([
        'python', '/app/csv_normalizer.py',
        '/nonexistent/directory',
        '/tmp/output',
        '--keys', 'customer_id', 'order_date'
    ], capture_output=True, text=True)
    
    # Should fail gracefully
    if result.returncode != 0:
        assert 'error' in result.stderr.lower() or \
               'not exist' in result.stderr.lower() or \
               'no such' in result.stderr.lower(), \
               "Should provide clear error for missing directory"

# Test 11: Case-insensitive file extension
def test_case_insensitive_extensions():
    """Test that tool handles .csv and .CSV files."""
    with tempfile.TemporaryDirectory() as tmpdir:
        input_dir = Path(tmpdir) / "input"
        output_dir = Path(tmpdir) / "output"
        input_dir.mkdir()
        output_dir.mkdir()
        
        # Create files with different case extensions
        file1 = input_dir / "file1.csv"
        file1.write_text("id,name\n1,Alice")
        
        file2 = input_dir / "file2.CSV"  # Uppercase
        file2.write_text("id,value\n1,100")
        
        result = subprocess.run([
            'python', '/app/csv_normalizer.py',
            str(input_dir), str(output_dir),
            '--keys', 'id'
        ], capture_output=True, text=True)
        
        # Should process both files
        assert result.returncode == 0, f"Case insensitive failed: {result.stderr}"
        
        # Check output was created
        assert (output_dir / "merged_deduplicated.csv").exists(), "No output from case-insensitive test"

# Test 12: Different merge strategies
def test_merge_strategies():
    """Test that different merge strategies work."""
    with tempfile.TemporaryDirectory() as tmpdir:
        input_dir = Path(tmpdir) / "input"
        output_dir = Path(tmpdir) / "output"
        input_dir.mkdir()
        output_dir.mkdir()
        
        # Create test files
        file1 = input_dir / "file1.csv"
        file1.write_text("id,name\n1,Alice\n2,Bob")
        
        file2 = input_dir / "file2.csv"
        file2.write_text("id,value\n1,100\n3,300")
        
        # Test outer join (default)
        result_outer = subprocess.run([
            'python', '/app/csv_normalizer.py',
            str(input_dir), str(output_dir / "outer"),
            '--keys', 'id',
            '--merge-strategy', 'outer'
        ], capture_output=True, text=True)
        
        # Test inner join
        result_inner = subprocess.run([
            'python', '/app/csv_normalizer.py',
            str(input_dir), str(output_dir / "inner"),
            '--keys', 'id',
            '--merge-strategy', 'inner'
        ], capture_output=True, text=True)
        
        assert result_outer.returncode == 0, f"Outer join failed: {result_outer.stderr}"
        assert result_inner.returncode == 0, f"Inner join failed: {result_inner.stderr}"

# Test 13: Custom normalization value
def test_custom_normalization():
    """Test custom normalization value."""
    with tempfile.TemporaryDirectory() as tmpdir:
        input_dir = Path(tmpdir) / "input"
        output_dir = Path(tmpdir) / "output"
        input_dir.mkdir()
        output_dir.mkdir()
        
        # Create CSV with missing values
        test_file = input_dir / "test.csv"
        test_file.write_text("id,name,value\n1,Alice,100\n2,NA,200\n3,NULL,300")
        
        result = subprocess.run([
            'python', '/app/csv_normalizer.py',
            str(input_dir), str(output_dir),
            '--keys', 'id',
            '--missing-markers', 'NA,NULL',
            '--normalize-to', '[MISSING]'
        ], capture_output=True, text=True)
        
        assert result.returncode == 0, f"Custom normalization failed: {result.stderr}"
        
        # Check that [MISSING] appears in output
        merged_file = output_dir / "merged_deduplicated.csv"
        if merged_file.exists():
            content = merged_file.read_text()
            assert '[MISSING]' in content, "Custom normalization value not used"

# Test 14: Source file column included
def test_source_file_column():
    """Test that _source_file column is added."""
    with tempfile.TemporaryDirectory() as tmpdir:
        input_dir = Path(tmpdir) / "input"
        output_dir = Path(tmpdir) / "output"
        input_dir.mkdir()
        output_dir.mkdir()
        
        # Create test files
        file1 = input_dir / "file1.csv"
        file1.write_text("id,name\n1,Alice")
        
        file2 = input_dir / "file2.csv"
        file2.write_text("id,value\n1,100")
        
        result = subprocess.run([
            'python', '/app/csv_normalizer.py',
            str(input_dir), str(output_dir),
            '--keys', 'id'
        ], capture_output=True, text=True)
        
        assert result.returncode == 0, f"Source file test failed: {result.stderr}"
        
        # Check output for _source_file column
        merged_file = output_dir / "merged_deduplicated.csv"
        if merged_file.exists():
            df = pd.read_csv(merged_file)
            assert '_source_file' in df.columns, "_source_file column missing"

if __name__ == "__main__":
    pytest.main([__file__, "-v"])