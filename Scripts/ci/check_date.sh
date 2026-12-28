#!/bin/bash
# Write is_second_instance to GITHUB_OUTPUT when this is the second occurrence of
# the current weekday within the month.
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${script_dir}/lib.sh"

day_of_month=$(date +%-d)
week_of_month=$(( (day_of_month - 1) / 7 + 1 ))

if [[ $week_of_month -eq 2 ]]; then
  echo "is_second_instance=true" >> "$GITHUB_OUTPUT"
else
  echo "is_second_instance=false" >> "$GITHUB_OUTPUT"
fi

echo "Date check complete."
