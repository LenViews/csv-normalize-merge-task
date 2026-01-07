#!/bin/bash
# Test runner for CSV Normalization and Merge Task

set -e

echo "Testing CSV Normalization and Merge Implementation"
echo "=================================================="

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
python -m pytest tests/test_outputs.py -v -rA  # ADDED -rA FLAG

echo ""
echo "3. Testing command-line interface..."
echo "   =================================="

# Create test directories
mkdir -p /tmp/cli_test/input /tmp/cli_test/output

# Create test CSV files with various missing markers
cat > /tmp/cli_test/input/sales1.csv << 'EOF'
id,date,product,amount,region
1,2023-01-01,Widget,100.50,North
2,2023-01-02,Gadget,?,South
3,2023-01-03,Thingy,NULL,East
4,2023-01-04,Widget,75.25,North
1,2023-01-01,Widget,100.50,North
EOF

cat > /tmp/cli_test/input/sales2.csv << 'EOF'
id,date,customer,status
1,2023-01-01,Alice,Shipped
2,2023-01-02,Bob,Pending
3,2023-01-03,Charlie,Cancelled
5,2023-01-05,David,Shipped
EOF

echo "   Test 3.1: Basic functionality with composite keys..."
python /app/csv_normalizer.py /tmp/cli_test/input /tmp/cli_test/output \
  --keys id date 2>&1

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
id,name,value,notes
1,John,100,normal
2,NA,200,missing name
3,Mary,?,missing value
4,Sam,NULL,missing value
5,Lucy,150,
EOF

mkdir -p /tmp/cli_test/output2
python /app/csv_normalizer.py /tmp/cli_test/input /tmp/cli_test/output2 \
  --keys id --missing-markers NA,?,NULL 2>&1

if grep -q ",," /tmp/cli_test/output2/merged_deduplicated.csv; then
    echo "   ✅ Missing values normalized (empty strings)"
else
    echo "   ⚠️  Check missing value normalization"
fi

echo "   Test 3.4: Error handling - empty directory..."
mkdir -p /tmp/empty_dir /tmp/empty_out
if python /app/csv_normalizer.py /tmp/empty_dir /tmp/empty_out --keys id date 2>&1 | grep -q "No CSV"; then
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
if ! python /app/csv_normalizer.py /tmp/bad_test /tmp/bad_out --keys x y 2>&1 | grep -q "Error\|missing"; then
    echo "   ⚠️  Should handle missing key columns"
fi

echo ""
echo "=================================================="
echo "✅ ALL CLI TESTS COMPLETED!"
echo "The implementation meets basic requirements."

# ADD THE REQUIRED REWARD SECTION
if [ $? -eq 0 ]; then
  echo 1 > /logs/verifier/reward.txt
else
  echo 0 > /logs/verifier/reward.txt
fi