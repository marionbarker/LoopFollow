#!/bin/bash
# Ensure a valid, current Distribution certificate; optionally nuke and recreate it.
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${script_dir}/lib.sh"

lf_require_env TEAMID GH_PAT MATCH_PASSWORD FASTLANE_KEY_ID FASTLANE_ISSUER_ID FASTLANE_KEY

cert_status_file="$PWD/new_certificate_needed.txt"

echo "::group::Creating/updating Distribution certificate"
bundle exec fastlane certs || lf_die "$LF_E_CERTS" "fastlane certs failed."
echo "::endgroup::"

echo "::group::Checking Distribution certificate"
bundle exec fastlane check_and_renew_certificates || \
  lf_die "$LF_E_CHECK_RENEW" "fastlane check_and_renew_certificates failed."
echo "::endgroup::"

cert_status=false
if [[ -f "${cert_status_file}" ]]; then
  cert_status=$(tr -d '\r\n' < "${cert_status_file}")
else
  echo "::warning::Certificate status file not found; defaulting to no renewal needed."
fi

echo "new_certificate_needed=$cert_status" >> "$GITHUB_OUTPUT"

enable_nuke=$(printf '%s' "${ENABLE_NUKE_CERTS:-}" | tr '[:upper:]' '[:lower:]')
force_nuke=$(printf '%s' "${FORCE_NUKE_CERTS:-}" | tr '[:upper:]' '[:lower:]')

if [[ "${cert_status}" == true ]]; then
  if [[ "${enable_nuke}" == true || "${force_nuke}" == true ]]; then
    echo "::group::Nuking certificates"
    bundle exec fastlane nuke_certs || lf_die "$LF_E_NUKE" "fastlane nuke_certs failed."
    echo "::endgroup::"

    echo "::group::Recreating Distribution certificate"
    bundle exec fastlane certs || lf_die "$LF_E_RECREATE" "fastlane certs (recreate) failed."
    echo "::endgroup::"
  else
    lf_die "$LF_E_NO_VALID_CERT" \
      "No valid Distribution certificate found and ENABLE_NUKE_CERTS is not 'true' (renewal skipped)."
  fi
elif [[ "${enable_nuke}" != true ]]; then
  echo "::notice::Automated certificate renewal is disabled because ENABLE_NUKE_CERTS is not 'true'."
fi

echo "Certificates OK."
