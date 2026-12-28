#!/bin/bash
# Upload the built archive to TestFlight via fastlane.
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${script_dir}/lib.sh"

lf_require_env TEAMID GH_PAT MATCH_PASSWORD FASTLANE_KEY_ID FASTLANE_ISSUER_ID FASTLANE_KEY

echo "::group::Uploading to TestFlight"
bundle exec fastlane release || lf_die "$LF_E_RELEASE" "fastlane release (TestFlight) failed."
echo "::endgroup::"

echo "Release complete."
