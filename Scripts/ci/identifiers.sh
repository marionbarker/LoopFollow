#!/bin/bash
# Create or update the App Store Connect bundle identifiers for LoopFollow.
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${script_dir}/lib.sh"

lf_require_env TEAMID GH_PAT MATCH_PASSWORD FASTLANE_KEY_ID FASTLANE_ISSUER_ID FASTLANE_KEY

echo "::group::Provisioning identifiers"
bundle exec fastlane identifiers || lf_die "$LF_E_IDENTIFIERS" "fastlane identifiers failed."
echo "::endgroup::"

echo "Identifiers complete."
