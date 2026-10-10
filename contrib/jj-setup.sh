#!/usr/bin/env bash
# Configure repo-local jj settings for this fork (idempotent).
#
# Run once after a fresh clone (`jj git clone` or `git clone`). Repo-level jj
# config lives under ~/.config/jj/repos/ rather than inside the repo, so a fresh
# clone defaults trunk() to master@origin and locks the patch stack immutable.
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd)
cd "$repo"

if [[ ! -d .jj ]]; then
    jj git init --colocate
fi

upstream_url="https://github.com/helix-editor/helix"
disabled_push_url="https://no-push.invalid/helix-editor/helix"
if jj git remote list --no-pager | awk '{print $1}' | grep -qx 'upstream'; then
    jj git remote set-url upstream --fetch "$upstream_url"
    jj git remote set-url upstream --push "$disabled_push_url"
else
    jj git remote add --push-url "$disabled_push_url" upstream "$upstream_url"
fi

jj config set --repo 'revset-aliases."trunk()"' master@upstream
jj config set --repo git.fetch '["upstream", "origin"]'
jj config set --repo git.push origin
jj config set --repo 'remotes.upstream.fetch-bookmarks' master

# Clear any legacy revsets.log override so jj's builtin_log() exposes accidental forks.
if [[ -n "$(jj config list --repo --no-pager revsets.log 2>/dev/null)" ]]; then
    jj config unset --repo revsets.log
fi

# Fetch before tracking so master@upstream exists for trunk().
jj git fetch
jj bookmark track master@origin

echo "jj-setup: ready (trunk=$(jj config get 'revset-aliases."trunk()"'))"
