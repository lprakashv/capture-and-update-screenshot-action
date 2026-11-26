#!/usr/bin/env bash
set -euo pipefail

git check-ref-format --branch "$BASE" > /dev/null
git check-ref-format --branch "$BRANCH" > /dev/null
if [ "$BASE" = "$BRANCH" ]; then echo 'The update branch must differ from the base branch.' >&2; exit 1; fi
git config user.name 'github-actions[bot]'
git config user.email '41898282+github-actions[bot]@users.noreply.github.com'
git fetch origin "$BASE"
if [ "$(git rev-parse FETCH_HEAD)" != "$CAPTURE_COMMIT" ]; then
  echo 'The base branch moved after capture. Run the workflow again.' >&2
  exit 1
fi
if git ls-remote --exit-code --heads origin "$BRANCH" > /dev/null; then
  git fetch origin "$BRANCH"
  git switch -c "$BRANCH" FETCH_HEAD
  git merge --no-edit "$CAPTURE_COMMIT"
else
  git switch -c "$BRANCH" "$CAPTURE_COMMIT"
fi
node "$(dirname "$0")/publish.js" "$CONFIG" "$GITHUB_WORKSPACE" "$OUTPUT_DIR" "$RUNNER_TEMP/screenshot-files"
while IFS= read -r -d '' file; do git add -- "$file"; done < "$RUNNER_TEMP/screenshot-files"
if ! git diff --cached --quiet; then git commit -m 'Update screenshots'; fi
if git diff --quiet "$CAPTURE_COMMIT" HEAD; then
  echo 'The screenshots are already current.'
  exit 0
fi
git push origin "HEAD:refs/heads/$BRANCH"
existing=$(gh pr list --base "$BASE" --head "$BRANCH" --state open --json number --jq '.[0].number // empty')
if [ -z "$existing" ]; then
  gh pr create --base "$BASE" --head "$BRANCH" --title 'Update screenshots' --body 'Update the configured screenshots and Markdown section from the latest site build.'
fi
