#!/bin/bash
# Prepare the xcode-27 runner: select Xcode, patch Match, install gems, sync clock.
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${script_dir}/lib.sh"

echo "::group::Selecting Xcode"
sudo xcode-select --switch /Applications/Xcode_27.1.app/Contents/Developer || \
  lf_die "$LF_E_XCODE_SELECT" "Failed to select Xcode 27.1."
echo "::endgroup::"

echo "::group::Patching Match table printer"
lf_patch_match_tables
echo "::endgroup::"

echo "::group::Installing project dependencies"
bundle install || lf_die "$LF_E_BUNDLE_INSTALL" "bundle install failed."
echo "::endgroup::"

echo "::group::Syncing runner clock"
sudo sntp -sS time.windows.com || lf_die "$LF_E_SNTP" "Clock sync failed."
echo "::endgroup::"

echo "Setup complete."
