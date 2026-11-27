#!/usr/bin/env bash
# Pushes the automation test GIF and screenshots of one PR run to the
# `ci-media` branch, then creates or updates a single comment on the PR that
# shows them inline.
#
# Needs: GH_TOKEN, PR_NUMBER, HEAD_SHA, RUN_URL, TEST_OUTCOME, GITHUB_REPOSITORY,
# RUNNER_TEMP, and a checkout made by actions/checkout (its credentials push).
set -euo pipefail

branch=ci-media
marker='<!-- ci-e2e-web -->'
short_sha=${HEAD_SHA:0:7}
pr_dir="pr-${PR_NUMBER}"
work="${RUNNER_TEMP}/ci-media"
raw_base="https://github.com/${GITHUB_REPOSITORY}/raw/${branch}/${pr_dir}/${short_sha}"

git config --global user.name 'github-actions[bot]'
git config --global user.email '41898282+github-actions[bot]@users.noreply.github.com'

# Check out ci-media in a separate worktree, or start it as an orphan branch.
if git fetch --depth=1 origin "${branch}"; then
  git worktree add --detach "${work}" FETCH_HEAD
else
  git worktree add --orphan -b "${branch}" "${work}"
fi

# Keep only the latest run of this PR.
rm -rf "${work:?}/${pr_dir}"
mkdir -p "${work}/${pr_dir}/${short_sha}"
has_gif=false
if [ -f build/e2e/demo.gif ]; then
  cp build/e2e/demo.gif "${work}/${pr_dir}/${short_sha}/"
  has_gif=true
fi
shots=()
if [ -d build/e2e_screenshots ]; then
  for file in build/e2e_screenshots/*.png; do
    [ -e "${file}" ] || continue
    cp "${file}" "${work}/${pr_dir}/${short_sha}/"
    shots+=("$(basename "${file}")")
  done
fi

git -C "${work}" add -A
if ! git -C "${work}" diff --cached --quiet; then
  git -C "${work}" commit -q -m "e2e media for PR #${PR_NUMBER} at ${short_sha}"
  # Another PR may push at the same time; the folders differ, so rebase and
  # retry.
  for attempt in 1 2 3 4 5; do
    if git -C "${work}" push -q origin "HEAD:refs/heads/${branch}"; then
      break
    fi
    if [ "${attempt}" = 5 ]; then
      echo 'Could not push to ci-media.' >&2
      exit 1
    fi
    sleep $((attempt * 2))
    git -C "${work}" fetch -q origin "${branch}"
    git -C "${work}" rebase -q FETCH_HEAD
  done
fi

if [ "${TEST_OUTCOME}" = success ]; then
  status='✅ passed'
else
  status='❌ failed'
fi

body_file="${RUNNER_TEMP}/e2e-comment.md"
{
  echo "${marker}"
  echo "### Automation tests on web (headless Chrome): ${status} at \`${short_sha}\`"
  echo
  if [ "${has_gif}" = true ]; then
    echo "![Automation test run](${raw_base}/demo.gif)"
  else
    echo '_No screenshots were taken in this run._'
  fi
  echo
  if [ "${#shots[@]}" -gt 0 ]; then
    echo '<details><summary>Screenshots</summary>'
    echo
    for shot in "${shots[@]}"; do
      echo "**${shot%.png}**"
      echo
      echo "<img src=\"${raw_base}/${shot}\" width=\"260\">"
      echo
    done
    echo '</details>'
    echo
  fi
  echo "[Run log](${RUN_URL}). The Android automation tests run locally on an emulator before the PR is opened."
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
echo "Posted the automation test GIF on PR #${PR_NUMBER}."
