#!/bin/bash
# Build and archive a signed IPA via fastlane.
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${script_dir}/lib.sh"

lf_require_env TEAMID GH_PAT MATCH_PASSWORD FASTLANE_KEY_ID FASTLANE_ISSUER_ID FASTLANE_KEY

echo "::group::Building and archiving"
bundle exec fastlane build_LoopFollow || lf_die "$LF_E_BUILD" "fastlane build_LoopFollow failed."
echo "::endgroup::"

echo "Build complete."
