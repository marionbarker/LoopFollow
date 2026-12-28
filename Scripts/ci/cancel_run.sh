#!/bin/bash
# Cancel the current run when there is nothing to build, so it reports as
# "cancelled" rather than as a successful build.
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${script_dir}/lib.sh"

lf_require_env GH_TOKEN GITHUB_RUN_ID GITHUB_REPOSITORY

echo "Repository is up to date and no monthly build is due — cancelling this run so it is not reported as a successful build." >> "$GITHUB_STEP_SUMMARY"

gh run cancel "$GITHUB_RUN_ID" --repo "$GITHUB_REPOSITORY" || \
  lf_die "$LF_E_CANCEL" "Failed to cancel the current run."

# Keep the step alive until the cancellation lands, so the run ends as
# "cancelled" rather than completing successfully first.
for i in {1..30}; do
  state=$(gh run view "$GITHUB_RUN_ID" --repo "$GITHUB_REPOSITORY" --json status,conclusion --jq '(.conclusion // .status)' 2>/dev/null || true)
  if [[ "$state" == "cancelled" ]]; then
    echo "Run is cancelled." >> "$GITHUB_STEP_SUMMARY"
    exit 0
  fi
  sleep 1
done

echo "Timed out waiting for the run to be cancelled." >> "$GITHUB_STEP_SUMMARY"
