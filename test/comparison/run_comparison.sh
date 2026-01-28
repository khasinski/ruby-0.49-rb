#!/bin/bash

# Comparison test runner
RUBY049="/Users/hasik/Projects/ruby-0.49/fixed/ruby"
RUBY_IN_RUBY="ruby -I/Users/hasik/Projects/ruby-in-ruby/lib /Users/hasik/Projects/ruby-in-ruby/bin/ruby049"

TEST_DIR="/Users/hasik/Projects/ruby-in-ruby/test/comparison"

tests=(
  "test_arithmetic.rb"
  "test_comparison.rb"
  "test_strings.rb"
  "test_arrays.rb"
  "test_iterators.rb"
  "test_control.rb"
  "test_classes.rb"
  "test_methods.rb"
  "test_advanced.rb"
  "test_dict.rb"
  "test_symbols.rb"
  "test_abs_bug.rb"
  "test_edge_cases.rb"
  "test_bitwise.rb"
  "test_ranges.rb"
  "test_globals.rb"
  "test_inheritance.rb"
  "test_exceptions.rb"
  "test_misc.rb"
  "test_regex.rb"
  "test_sprintf.rb"
  "test_constants.rb"
  "test_truthiness.rb"
)

echo "========================================"
echo "Ruby 0.49 vs Ruby-in-Ruby Comparison"
echo "========================================"
echo

passed=0
failed=0

for test in "${tests[@]}"; do
  echo "Testing: $test"
  echo "----------------------------------------"

  # Run on real Ruby 0.49
  real_output=$($RUBY049 "$TEST_DIR/$test" 2>&1)
  real_exit=$?

  # Run on our Ruby-in-Ruby
  our_output=$($RUBY_IN_RUBY "$TEST_DIR/$test" 2>&1)
  our_exit=$?

  if [ "$real_output" = "$our_output" ]; then
    echo "✓ PASS - Output matches"
    ((passed++))
  else
    echo "✗ FAIL - Output differs"
    ((failed++))
    echo
    echo "Real Ruby 0.49 output:"
    echo "$real_output"
    echo
    echo "Ruby-in-Ruby output:"
    echo "$our_output"
    echo
    echo "Diff:"
    diff <(echo "$real_output") <(echo "$our_output")
  fi
  echo
done

echo "========================================"
echo "Results: $passed passed, $failed failed"
echo "========================================"
