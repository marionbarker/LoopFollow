#!/bin/bash
# Shared helpers and dedicated exit codes for the LoopFollow CI scripts.
# This file is meant to be sourced from the other scripts in scripts/ci/.

if [[ ${__LF_CI_LIB_SOURCED:-} ]]; then
  return 0
fi
__LF_CI_LIB_SOURCED=1

# Dedicated exit codes. Keep these in sync across CI scripts so callers (and
# the GitHub Actions log) can tell the various failure modes apart.
LF_E_GENERIC=1
LF_E_XCODE_SELECT=2
LF_E_MATCH_PATCH=3
LF_E_BUNDLE_INSTALL=4
LF_E_SNTP=5
LF_E_CERTS=10
LF_E_CHECK_RENEW=11
LF_E_NUKE=12
LF_E_RECREATE=13
LF_E_NO_VALID_CERT=14
LF_E_MISSING_ENV=30
LF_E_BUILD=40
LF_E_RELEASE=50
LF_E_VALID_TEAMID=60
LF_E_VALID_FASTLANE_KEY=61
LF_E_DECRYPT=62
LF_E_AGREEMENT=63
LF_E_VALIDATE_FASTLANE=64
LF_E_IDENTIFIERS=70
LF_E_ACCESS_MISSING=80
LF_E_ACCESS_CONNECT=81
LF_E_ACCESS_SCOPES=82
LF_E_MATCH_SECRETS=83
LF_E_CANCEL=84

# Print an error in GitHub-actions format and exit with the given dedicated code.
function lf_die() {
  local code=$1
  shift
  echo "::error::[exit ${code}] $*" >&2
  exit "${code}"
}

function lf_require_env() {
  local name
  for name in "$@"; do
    if [[ -z "${!name:-}" ]]; then
      lf_die "$LF_E_MISSING_ENV" "Required environment variable '${name}' is unset or empty."
    fi
  done
}

function lf_patch_match_tables() {
  local gem_dir table
  gem_dir=$(ruby -e 'puts Gem::Specification.find_by_name("fastlane").gem_dir' 2>/dev/null) || \
    lf_die "$LF_E_MATCH_PATCH" "Could not resolve the fastlane gem directory."
  table="${gem_dir}/match/lib/match/table_printer.rb"
  if [[ ! -f "${table}" ]]; then
    lf_die "$LF_E_MATCH_PATCH" "table_printer.rb not found at ${table}"
  fi
  sed -i '' "/puts(Terminal::Table.new(params))/d" "${table}" || \
    lf_die "$LF_E_MATCH_PATCH" "Failed to patch Match table printer at ${table}"
  echo "Patched Match table printer at ${table}"
}
