#!/bin/bash
# Validate the GH_PAT access token. If it has the required scopes, write
# "<name>=true" to GITHUB_OUTPUT. Pass the desired output variable name as $1
# (e.g. "has_permission" or "has_workflow_permission").
set -euo pipefail

output_name=${1:?usage: check_access.sh <output-var-name>}

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${script_dir}/lib.sh"

classic_pattern='^ghp_[a-zA-Z0-9]{36}$'
fine_pattern='^github_pat_[a-zA-Z0-9]{22}_[a-zA-Z0-9]{59}$'

provides_scopes=false
unknown_format=false

if [[ -z "${GH_PAT:-}" ]]; then
  lf_die "$LF_E_ACCESS_MISSING" "The GH_PAT secret is unset or empty. Set it and try again."
fi

if [[ "$GH_PAT" =~ $classic_pattern ]]; then
  provides_scopes=true
  echo "The GH_PAT secret is a structurally valid classic token."
elif [[ "$GH_PAT" =~ $fine_pattern ]]; then
  echo "The GH_PAT secret is a structurally valid fine-grained token."
else
  unknown_format=true
  echo "The GH_PAT secret does not have a known token format."
fi

# Attempt to capture the x-oauth-scopes of the token.
scopes=""
if ! scopes=$(curl -sS -f -I -H "Authorization: token $GH_PAT" https://api.github.com \
  | { grep -i '^x-oauth-scopes:' || true; } | cut -d ' ' -f2- | tr -d '\r'); then
  if [[ $unknown_format == true ]]; then
    lf_die "$LF_E_ACCESS_CONNECT" "Unable to connect to GitHub using the GH_PAT secret. Verify that it is set correctly (including the 'ghp_' or 'github_pat_' prefix) and try again."
  else
    lf_die "$LF_E_ACCESS_CONNECT" "Unable to connect to GitHub using the GH_PAT secret. Verify that the token exists and has not expired at https://github.com/settings/tokens. If necessary, regenerate or create a new token (and update the secret), then try again."
  fi
fi

if [[ "$scopes" =~ workflow ]]; then
  echo "The GH_PAT secret has repo and workflow permissions."
  echo "${output_name}=true" >> "$GITHUB_OUTPUT"
elif [[ "$scopes" =~ repo ]]; then
  echo "The GH_PAT secret has repo (but not workflow) permissions."
elif [[ $provides_scopes == true ]]; then
  if [[ -z "$scopes" ]]; then
    echo "The GH_PAT secret is valid and can be used to connect to GitHub, but it does not provide any permission scopes."
  else
    echo "The GH_PAT secret is valid and can be used to connect to GitHub, but it only provides the following permission scopes: $scopes"
  fi
  lf_die "$LF_E_ACCESS_SCOPES" "The GH_PAT secret is lacking at least the 'repo' permission scope required to access the Match-Secrets repository. Update the token permissions at https://github.com/settings/tokens (to include the 'repo' and 'workflow' scopes) and try again."
else
  echo "The GH_PAT secret is valid and can be used to connect to GitHub, but it does not provide inspectable scopes. Assuming that the 'repo' and 'workflow' permission scopes required to access the Match-Secrets repository and perform automations are present."
  echo "${output_name}=true" >> "$GITHUB_OUTPUT"
fi

echo "Access token OK."
