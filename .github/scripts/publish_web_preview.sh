#!/usr/bin/env bash
# Uploads build/web as a preview version of the Cloudflare Worker
# `ourmoney-dev` with the alias pr-<number>, then creates or updates a single
# comment on the PR with the preview URL.
#
# Needs: CLOUDFLARE_API_TOKEN, CLOUDFLARE_ACCOUNT_ID, WRANGLER_VERSION,
# GH_TOKEN, PR_NUMBER, HEAD_SHA, RUN_URL, GITHUB_REPOSITORY, RUNNER_TEMP.
set -euo pipefail

marker='<!-- ci-web-preview -->'
short_sha=${HEAD_SHA:0:7}
alias="pr-${PR_NUMBER}"
log="${RUNNER_TEMP}/wrangler-preview.log"
check_log="${RUNNER_TEMP}/wrangler-deployments.log"

# Preview versions need an existing Worker, and the first push to main
# creates it. Until then, skip the preview instead of failing the PR.
if ! npx --yes "wrangler@${WRANGLER_VERSION}" deployments list > "${check_log}" 2>&1; then
  cat "${check_log}"
  if grep -qiE '10007|does not exist|not found|script_not_found' "${check_log}"; then
    echo '::notice::The Worker ourmoney-dev does not exist yet (the first push to main creates it): no web preview for this PR.'
    exit 0
  fi
  echo 'Could not check the Worker ourmoney-dev.' >&2
  exit 1
fi

npx --yes "wrangler@${WRANGLER_VERSION}" versions upload \
  --preview-alias "${alias}" \
  --message "PR #${PR_NUMBER} at ${short_sha}" 2>&1 | tee "${log}"

url=$(grep -oE "https://${alias}-[A-Za-z0-9.-]+\.workers\.dev" "${log}" | head -n 1 || true)
if [ -z "${url}" ]; then
  echo 'Could not find the preview URL in the wrangler output.' >&2
  exit 1
fi

body_file="${RUNNER_TEMP}/web-preview-comment.md"
{
  echo "${marker}"
  echo "### Web preview (flavor \`dev\`, Firebase project \`dev\`) at \`${short_sha}\`"
  echo
  echo "${url}"
  echo
  echo "[Run log](${RUN_URL}). Source maps are not deployed."
} > "${body_file}"

comment_id=$(gh api --paginate "repos/${GITHUB_REPOSITORY}/issues/${PR_NUMBER}/comments" \
  --jq ".[] | select(.body | startswith(\"${marker}\")) | .id" | head -n 1)
if [ -n "${comment_id}" ]; then
  gh api --method PATCH "repos/${GITHUB_REPOSITORY}/issues/comments/${comment_id}" \
    -F "body=@${body_file}" > /dev/null
else
  gh api --method POST "repos/${GITHUB_REPOSITORY}/issues/${PR_NUMBER}/comments" \
    -F "body=@${body_file}" > /dev/null
fi
echo "Posted the web preview URL on PR #${PR_NUMBER}: ${url}"
