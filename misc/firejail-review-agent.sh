#!/bin/bash
# firejail-review-agent.sh -- firejail sandbox for b4 review agents
#
# The repository and real HOME are mounted read-only.  HOME env is
# redirected to a temporary copy containing only agent auth config.
# .git/b4-review/ is the sole writable path in the repository.
#
# Requires: firejail
#
# Note: firejail cannot fully hide the real HOME from the agent
# (read-only != invisible).  For stronger isolation, prefer
# bwrap-review-agent.sh which replaces HOME entirely.
#
# Usage -- set as your review-agent-command in git config:
#
#   [b4]
#     review-agent-command = misc/firejail-review-agent.sh cursor-agent --yolo
#     review-agent-prompt-path = .git/agent-reviewer.md

set -euo pipefail

mydir="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=review-agent-sandbox-lib.sh
. "$mydir/review-agent-sandbox-lib.sh"

if ! command -v firejail >/dev/null 2>&1; then
    echo >&2 "firejail-review-agent: firejail not found, running agent without sandbox"
    export HOME="$sandbox_home"
    exec "$@"
fi

# Mount layout:
#
#   $real_home    read-only   real HOME (still visible but not writable;
#                             ~/.ssh, ~/.gnupg are readable -- use bwrap
#                             wrapper if this is a concern)
#   $topdir       read-only   the git repository
#   $review_dir   read-write  .git/b4-review/ -- review output
#   /tmp          read-write  private tmpfs (empty, ephemeral)
#   /dev          read-write  minimal private devtmpfs
#   HOME env      sandbox_home  agent looks here for config by default
#
# Capabilities: all dropped.  No new privileges, no root.
#
export HOME="$sandbox_home"
firejail --noprofile \
    --read-only="${real_home}" \
    --read-only="$topdir" \
    --read-write="$review_dir" \
    --private-tmp \
    --private-dev \
    --caps.drop=all \
    --nonewprivs \
    --noroot \
    -- "$@"
