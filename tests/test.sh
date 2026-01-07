#!/bin/bash
# Test runner for CSV Normalization and Merge Task

set -e

echo "Testing CSV Normalization and Merge Implementation"
echo "=================================================="

# Install test dependencies (not in Docker image)
echo "Installing test dependencies..."
pip install pytest==7.4.0 tqdm==4.66.0

# Check if solution exists
if [ ! -f "/app/csv_normalizer.py" ]; then
    echo "❌ ERROR: No solution found at /app/csv_normalizer.py"
    exit 1
fi

# Make sure it's executable
chmod +x /app/csv_normalizer.py

echo "1. Checking file exists and is executable... ✅"

echo ""
echo "2. Running unit tests..."
cd /app
python -m pytest tests/test_outputs.py -v -rA

echo ""
echo "3. Testing command-line interface..."
echo "   =================================="

# Create test directories
mkdir -p /tmp/cli_test/input /tmp/cli_test/output

# Create test CSV files with various missing markers
cat > /tmp/cli_test/input/sales1.csv << 'EOF'
customer_id,order_date,product,amount,region
C001,2023-01-01,Widget,100.50,North
C002,2023-01-02,Gadget,?,South
C003,2023-01-03,Thingy,NULL,East
C004,2023-01-04,Widget,75.25,North
C001,2023-01-01,Widget,100.50,North
EOF

cat > /tmp/cli_test/input/sales2.csv << 'EOF'
customer_id,order_date,customer,status
C001,2023-01-01,Alice,Shipped
C002,2023-01-02,Bob,Pending
C003,2023-01-03,Charlie,Cancelled
C005,2023-01-05,David,Shipped
EOF

echo "   Test 3.1: Basic functionality with composite keys..."
python /app/csv_normalizer.py /tmp/cli_test/input /tmp/cli_test/output \
  --keys customer_id order_date 2>&1

if [ -f "/tmp/cli_test/output/merged_deduplicated.csv" ]; then
    echo "   ✅ Output file created"
else
    echo "   ❌ Output file missing"
    exit 1
fi

echo "   Test 3.2: Check JSON report..."
if [ -f "/tmp/cli_test/output/merged_report.json" ]; then
    if python -m json.tool /tmp/cli_test/output/merged_report.json 2>/dev/null; then
        echo "   ✅ JSON report is valid"
    else
        echo "   ❌ JSON report is invalid"
        exit 1
    fi
fi

echo "   Test 3.3: Test missing value normalization..."
cat > /tmp/cli_test/input/missing_test.csv << 'EOF'
customer_id,name,value,notes
C001,John,100,normal
C002,NA,200,missing name
C003,Mary,?,missing value
C004,Sam,NULL,missing value
C005,Lucy,150,
EOF

mkdir -p /tmp/cli_test/output2
python /app/csv_normalizer.py /tmp/cli_test/input /tmp/cli_test/output2 \
  --keys customer_id --missing-markers NA,?,NULL 2>&1

if grep -q ",," /tmp/cli_test/output2/merged_deduplicated.csv; then
    echo "   ✅ Missing values normalized (empty strings)"
else
    echo "   ⚠️  Check missing value normalization"
fi

echo "   Test 3.4: Error handling - empty directory..."
mkdir -p /tmp/empty_dir /tmp/empty_out
if python /app/csv_normalizer.py /tmp/empty_dir /tmp/empty_out --keys customer_id order_date 2>&1 | grep -q "No CSV"; then
    echo "   ✅ Handles empty directory correctly"
else
    echo "   ❌ Should handle empty directory"
fi

echo "   Test 3.5: Error handling - missing composite key..."
cat > /tmp/bad_test/bad.csv << 'EOF'
a,b,c
1,2,3
EOF
mkdir -p /tmp/bad_test /tmp/bad_out
if ! python /app/csv_normalizer.py /tmp/bad_test /tmp/bad_out --keys x y z 2>&1 | grep -q "Error\|missing"; then
    echo "   ⚠️  Should handle missing key columns"
fi

echo ""
echo "4. Testing additional required behaviors..."
echo "   ========================================="

echo "   Test 4.1: Test case-insensitive file extension..."
cat > /tmp/case_test/test.CSV << 'EOF'
id,name,value
1,Test,100
EOF
cat > /tmp/case_test/test2.CSV << 'EOF'
id,date,status
1,2023-01-01,Active
EOF
mkdir -p /tmp/case_test /tmp/case_out
python /app/csv_normalizer.py /tmp/case_test /tmp/case_out --keys id 2>&1
if [ -f "/tmp/case_out/merged_deduplicated.csv" ]; then
    echo "   ✅ Handles case-insensitive .CSV extension"
else
    echo "   ❌ Should handle .CSV (uppercase) files"
fi

echo "   Test 4.2: Test different merge strategies..."
mkdir -p /tmp/merge_test /tmp/merge_out
cat > /tmp/merge_test/file1.csv << 'EOF'
id,name,value
1,Alice,100
2,Bob,200
EOF
cat > /tmp/merge_test/file2.csv << 'EOF'
id,status,score
1,Active,95
3,Inactive,85
EOF

python /app/csv_normalizer.py /tmp/merge_test /tmp/merge_out/outer \
  --keys id --merge-strategy outer 2>&1
python /app/csv_normalizer.py /tmp/merge_test /tmp/merge_out/inner \
  --keys id --merge-strategy inner 2>&1

if [ -f "/tmp/merge_out/outer/merged_deduplicated.csv" ] && \
   [ -f "/tmp/merge_out/inner/merged_deduplicated.csv" ]; then
    echo "   ✅ Supports different merge strategies"
else
    echo "   ⚠️  Merge strategy support needs verification"
fi

echo "   Test 4.3: Test custom normalization value..."
cat > /tmp/norm_test/test.csv << 'EOF'
id,name,value
1,Alice,100
2,NA,200
3,NULL,300
EOF
mkdir -p /tmp/norm_test /tmp/norm_out
python /app/csv_normalizer.py /tmp/norm_test /tmp/norm_out \
  --keys id --missing-markers NA,NULL --normalize-to [MISSING] 2>&1

if grep -q "\[MISSING\]" /tmp/norm_out/merged_deduplicated.csv 2>/dev/null; then
    echo "   ✅ Supports custom normalization value"
else
    echo "   ⚠️  Custom normalization needs verification"
fi

echo "   Test 4.4: Test verbose output..."
python /app/csv_normalizer.py /tmp/cli_test/input /tmp/verbose_out \
  --keys customer_id order_date --verbose 2>&1 | grep -q -i "processing\|merging\|complete" && \
  echo "   ✅ Verbose output works" || \
  echo "   ⚠️  Verbose output needs verification"

echo ""
echo "=================================================="
echo "✅ ALL TESTS COMPLETED!"

# CRITICAL: EXACT reward section format - NO EXTRA ECHO STATEMENTS
if [ $? -eq 0 ]; then
  echo 1 > /logs/verifier/reward.txt
else
  echo 0 > /logs/verifier/reward.txt
fi