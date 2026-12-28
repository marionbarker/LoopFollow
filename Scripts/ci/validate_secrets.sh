#!/bin/bash
# Validate the App Store Connect/Match secrets on a macOS runner.
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${script_dir}/lib.sh"

lf_require_env TEAMID MATCH_PASSWORD FASTLANE_ISSUER_ID FASTLANE_KEY_ID FASTLANE_KEY

echo "::group::Syncing runner clock"
sudo sntp -sS time.windows.com || lf_die "$LF_E_SNTP" "Clock sync failed."
echo "::endgroup::"

echo "::group::Installing project dependencies"
bundle install || lf_die "$LF_E_BUNDLE_INSTALL" "bundle install failed."
echo "::endgroup::"

# TEAMID must be exactly 10 uppercase letters/numbers.
if [[ ${#TEAMID} -ne 10 || ! "$TEAMID" =~ ^[A-Z0-9]+$ ]]; then
  lf_die "$LF_E_VALID_TEAMID" "TEAMID is set but invalid (expected 10 uppercase letters/numbers)."
fi

# FASTLANE_KEY_ID must be exactly 10 uppercase letters/numbers.
if [[ ${#FASTLANE_KEY_ID} -ne 10 || ! "$FASTLANE_KEY_ID" =~ ^[A-Z0-9]+$ ]]; then
  lf_die "$LF_E_VALID_FASTLANE_KEY" "FASTLANE_KEY_ID is set but invalid (expected 10 uppercase letters/numbers)."
fi

# FASTLANE_ISSUER_ID must be a UUID (optionally braced).
issuer_pattern='^\{?[A-F0-9a-f]{8}-[A-F0-9a-f]{4}-[A-F0-9a-f]{4}-[A-F0-9a-f]{4}-[A-F0-9a-f]{12}\}?$'
if [[ ! "$FASTLANE_ISSUER_ID" =~ $issuer_pattern ]]; then
  lf_die "$LF_E_VALID_FASTLANE_KEY" "FASTLANE_ISSUER_ID is set but invalid (expected a UUID)."
fi

# FASTLANE_KEY must be a valid PKCS#8 private key (a *.p8 API key).
echo "$FASTLANE_KEY" | openssl pkcs8 -nocrypt >/dev/null 2>&1 || \
  lf_die "$LF_E_VALID_FASTLANE_KEY" "FASTLANE_KEY is set but invalid (expected a *.p8 API key)."

echo "::group::Running fastlane validate_secrets"
if ! bundle exec fastlane validate_secrets 2>&1 | tee fastlane.log; then
  if grep -q "Couldn't decrypt the repo" fastlane.log; then
    lf_die "$LF_E_DECRYPT" "Unable to decrypt the Match-Secrets repository using MATCH_PASSWORD."
  fi
  if grep -q "Your certificate .* is not valid" fastlane.log; then
    echo "::notice::Your Distribution certificate is invalid or expired. Automated renewal will be attempted."
  elif grep -q -e "required agreement" -e "license agreement" fastlane.log; then
    lf_die "$LF_E_AGREEMENT" "App Store Connect requires an agreement/license to be accepted."
  elif grep -q "No code signing identity found" fastlane.log; then
    echo "::notice::No App Store Distribution certificate found yet (readonly check). It will be created or renewed by the 'Create Certificates' workflow."
  else
    lf_die "$LF_E_VALIDATE_FASTLANE" "Fastlane could not complete the secrets check."
  fi
fi
echo "::endgroup::"

echo "Secrets validation complete."
