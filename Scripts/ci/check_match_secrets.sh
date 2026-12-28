#!/bin/bash
# Validate that a private '<owner>/Match-Secrets' repository exists, creating one
# if needed. Uses the GH_PAT token through the gh CLI.
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${script_dir}/lib.sh"

lf_require_env GITHUB_REPOSITORY_OWNER GH_PAT

owner=$GITHUB_REPOSITORY_OWNER
repo_name="Match-Secrets"
repo_spec="${owner}/${repo_name}"

# If the repository does not exist, try to create a private one.
if ! visibility=$(gh repo view "${repo_spec}" --json visibility | jq --raw-output '.visibility | ascii_downcase'); then
  echo "A '${repo_spec}' repository could not be found using the GH_PAT secret. Attempting to create one..."
  if gh repo create "${repo_spec}" --private >/dev/null \
      && [[ "$(gh repo view "${repo_spec}" --json visibility | jq --raw-output '.visibility | ascii_downcase')" == "private" ]]; then
    echo "Created a private '${repo_spec}' repository."
  else
    lf_die "$LF_E_MATCH_SECRETS" "Unable to create a private '${repo_spec}' repository. Create a private '${repo_name}' repository manually and try again. If a private '${repo_name}' repository already exists, verify that the token permissions of the GH_PAT are set correctly (or update them) at https://github.com/settings/tokens and try again."
  fi
elif [[ "$visibility" == "public" ]]; then
  lf_die "$LF_E_MATCH_SECRETS" "A '${repo_spec}' repository was found, but it is public. Change the repository visibility to private (or delete it) and try again. If necessary, a private repository will be created for you."
else
  echo "Found a private '${repo_spec}' repository to use."
fi

echo "Match-Secrets OK."
