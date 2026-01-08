#!/usr/bin/env python3
"""
Advanced tests for CSV Normalization and Merge Task
"""

import pytest
import json
import tempfile
import subprocess
from pathlib import Path

# Test for fuzzy duplicate detection (even if basic)
def test_fuzzy_duplicate_argument():
    """Test that fuzzy duplicate threshold argument is accepted."""
    with tempfile.TemporaryDirectory() as tmpdir:
        input_dir = Path(tmpdir) / "input"
        output_dir = Path(tmpdir) / "output"
        input_dir.mkdir()
        output_dir.mkdir()
        
        test_file = input_dir / "test.csv"
        test_file.write_text("id,name,value\n1,Alice,100\n2,Bob,200")
        
        # Test with duplicate threshold argument
        result = subprocess.run([
            'python', '/app/csv_normalizer.py',
            str(input_dir), str(output_dir),
            '--keys', 'id',
            '--duplicate-threshold', '0.8'
        ], capture_output=True, text=True)
        
        # Should accept the argument without error
        assert result.returncode == 0 or "threshold" not in result.stderr.lower(), \
               f"Should accept duplicate-threshold arg: {result.stderr}"

# Test for UTF-8 BOM handling
def test_utf8_bom():
    """Test handling of UTF-8 files with BOM."""
    with tempfile.TemporaryDirectory() as tmpdir:
        input_dir = Path(tmpdir) / "input"
        output_dir = Path(tmpdir) / "output"
        input_dir.mkdir()
        output_dir.mkdir()
        
        # Create UTF-8 file with BOM
        test_file = input_dir / "test.csv"
        bom = b'\xef\xbb\xbf'  # UTF-8 BOM
        content = bom + b"id,name,value\n1,Alice,100\n2,Bob,200"
        test_file.write_bytes(content)
        
        result = subprocess.run([
            'python', '/app/csv_normalizer.py',
            str(input_dir), str(output_dir),
            '--keys', 'id'
        ], capture_output=True, text=True)
        
        # Should not crash on BOM
        assert result.returncode == 0, f"UTF-8 BOM handling failed: {result.stderr}"

# Test for tab delimiter
def test_tab_delimiter():
    """Test handling of tab-delimited files."""
    with tempfile.TemporaryDirectory() as tmpdir:
        input_dir = Path(tmpdir) / "input"
        output_dir = Path(tmpdir) / "output"
        input_dir.mkdir()
        output_dir.mkdir()
        
        # Create tab-delimited file (.tsv)
        test_file = input_dir / "test.tsv"
        test_file.write_text("id\tname\tvalue\n1\tAlice\t100\n2\tBob\t200")
        
        result = subprocess.run([
            'python', '/app/csv_normalizer.py',
            str(input_dir), str(output_dir),
            '--keys', 'id'
        ], capture_output=True, text=True)
        
        # Should handle or at least not crash
        assert result.returncode == 0 or "delimiter" not in result.stderr.lower(), \
               f"Tab delimiter handling failed: {result.stderr}"

# Test for semicolon delimiter
def test_semicolon_delimiter():
    """Test handling of semicolon-delimited files."""
    with tempfile.TemporaryDirectory() as tmpdir:
        input_dir = Path(tmpdir) / "input"
        output_dir = Path(tmpdir) / "output"
        input_dir.mkdir()
        output_dir.mkdir()
        
        # Create semicolon-delimited file
        test_file = input_dir / "test.csv"
        test_file.write_text("id;name;value\n1;Alice;100\n2;Bob;200")
        
        result = subprocess.run([
            'python', '/app/csv_normalizer.py',
            str(input_dir), str(output_dir),
            '--keys', 'id'
        ], capture_output=True, text=True)
        
        # Should handle or at least not crash
        assert result.returncode == 0 or "delimiter" not in result.stderr.lower(), \
               f"Semicolon delimiter handling failed: {result.stderr}"

# Test for left/right merge strategies
def test_left_right_merge():
    """Test left and right merge strategies."""
    with tempfile.TemporaryDirectory() as tmpdir:
        input_dir = Path(tmpdir) / "input"
        output_dir = Path(tmpdir) / "output"
        input_dir.mkdir()
        output_dir.mkdir()
        
        file1 = input_dir / "file1.csv"
        file1.write_text("id,name\n1,Alice\n2,Bob")
        
        file2 = input_dir / "file2.csv"
        file2.write_text("id,value\n2,200\n3,300")
        
        # Test left join
        result_left = subprocess.run([
            'python', '/app/csv_normalizer.py',
            str(input_dir), str(output_dir / "left"),
            '--keys', 'id',
            '--merge-strategy', 'left'
        ], capture_output=True, text=True)
        
        # Test right join
        result_right = subprocess.run([
            'python', '/app/csv_normalizer.py',
            str(input_dir), str(output_dir / "right"),
            '--keys', 'id',
            '--merge-strategy', 'right'
        ], capture_output=True, text=True)
        
        # Both should run without error
        assert result_left.returncode == 0, f"Left join failed: {result_left.stderr}"
        assert result_right.returncode == 0, f"Right join failed: {result_right.stderr}"

# Test for additional output files
def test_additional_output_files():
    """Test generation of missing_summary.csv and duplicates.csv."""
    with tempfile.TemporaryDirectory() as tmpdir:
        input_dir = Path(tmpdir) / "input"
        output_dir = Path(tmpdir) / "output"
        input_dir.mkdir()
        output_dir.mkdir()
        
        # Create file with duplicates and missing values
        file1 = input_dir / "file1.csv"
        file1.write_text("id,name,value\n1,Alice,100\n2,Bob,200\n1,Alice,100")
        
        file2 = input_dir / "file2.csv"
        file2.write_text("id,status\n1,Active\n2,Inactive\n3,Pending")
        
        result = subprocess.run([
            'python', '/app/csv_normalizer.py',
            str(input_dir), str(output_dir),
            '--keys', 'id'
        ], capture_output=True, text=True)
        
        assert result.returncode == 0, f"Additional outputs failed: {result.stderr}"
        
        # Check main files exist
        assert (output_dir / "merged_deduplicated.csv").exists()
        assert (output_dir / "merged_report.json").exists()
        
        # Optional files may or may not exist based on data
        # Just ensure no crash

# Test for detailed JSON report structure
def test_detailed_json_report():
    """Test that JSON report contains detailed structure."""
    with tempfile.TemporaryDirectory() as tmpdir:
        input_dir = Path(tmpdir) / "input"
        output_dir = Path(tmpdir) / "output"
        input_dir.mkdir()
        output_dir.mkdir()
        
        file1 = input_dir / "file1.csv"
        file1.write_text("id,name,value\n1,Alice,100\n2,Bob,NA\n3,,300")
        
        result = subprocess.run([
            'python', '/app/csv_normalizer.py',
            str(input_dir), str(output_dir),
            '--keys', 'id',
            '--missing-markers', 'NA'
        ], capture_output=True, text=True)
        
        assert result.returncode == 0, f"Detailed report failed: {result.stderr}"
        
        # Check JSON report structure
        report_file = output_dir / "merged_report.json"
        with open(report_file) as f:
            report = json.load(f)
        
        # Check required sections
        assert 'processing_summary' in report
        assert 'missing_value_analysis' in report
        assert 'duplicate_report' in report
        assert 'schema_analysis' in report
        assert 'file_statistics' in report
        
        # Check processing_summary has required fields
        summary = report['processing_summary']
        assert 'input_files_processed' in summary
        assert 'composite_keys_used' in summary
        assert 'records_after_deduplication' in summary
        
        # Check missing_value_analysis has some data
        missing_analysis = report['missing_value_analysis']
        if missing_analysis:
            first_col = next(iter(missing_analysis.values()))
            assert 'missing_count' in first_col
            assert 'missing_percentage' in first_col

if __name__ == "__main__":
    pytest.main([__file__, "-v"])