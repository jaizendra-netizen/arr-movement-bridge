#!/bin/sh
# All customers and amounts in examples/ are made up.
set -e
mix arr examples/q1.csv
echo ---
mix arr examples/q1.csv --usage --discounts ignore
echo ---
mix arr.bridge examples/q1.csv examples/q2.csv
