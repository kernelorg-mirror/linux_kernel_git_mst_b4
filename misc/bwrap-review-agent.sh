#!/bin/bash
# bwrap-review-agent.sh -- bubblewrap sandbox for b4 review agents
#
# Full filesystem isolation: the entire filesystem is mounted
# read-only, real HOME is replaced with a temporary copy containing
# only agent auth config, and .git/b4-review/ is the sole writable
# path.  Agent binaries installed under HOME (npm, pip, cargo) are
# re-exposed read-only.
#
# Requires: bubblewrap (bwrap)
#
# Usage -- set as your review-agent-command in git config:
#
#   [b4]
#     review-agent-command = misc/bwrap-review-agent.sh cursor-agent --yolo
#     review-agent-prompt-path = .git/agent-reviewer.md

set -euo pipefail

mydir="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=review-agent-sandbox-lib.sh
. "$mydir/review-agent-sandbox-lib.sh"

if ! command -v bwrap >/dev/null 2>&1; then
    echo >&2 "bwrap-review-agent: bwrap not found, running agent without sandbox"
    export HOME="$sandbox_home"
    exec "$@"
fi

# Mount layout (later mounts override earlier ones):
#
#   /                    read-only   entire host filesystem
#   /dev                 read-write  minimal private devtmpfs
#   /proc                read-only   procfs
#   /tmp                 read-write  private tmpfs (empty, ephemeral)
#   $real_home           read-write  sandbox_home replaces real HOME;
#                                    ~/.ssh, ~/.gnupg, etc. are invisible
#   $real_home/.local/   read-only   agent binaries (pip, pipx installs)
#   $real_home/.npm-*/   read-only   agent binaries (npm global installs)
#   $real_home/.cargo/   read-only   agent binaries (cargo installs)
#   $real_home/.nvm|...  read-only   node version managers
#   $topdir              read-only   the git repository
#   $review_dir          read-write  .git/b4-review/ -- review output
#
bwrap_args=(
    --ro-bind / /                          # base: everything read-only
    --dev /dev                             # private /dev
    --proc /proc                           # procfs
    --tmpfs /tmp                           # private /tmp
    --bind "$sandbox_home" "${real_home}"  # replace HOME with sandbox copy
    --ro-bind "$topdir" "$topdir"          # repo read-only
    --bind "$review_dir" "$review_dir"     # review output writable
)

# Re-expose directories under real HOME that contain agent binaries
# and their libraries/runtimes (symlinks often point into lib dirs).
# These are mounted read-only on top of the sandbox HOME.
for d in \
    .local/bin .local/share/cursor-agent \
    .npm-global \
    .cargo/bin \
    .nvm .fnm .volta \
; do
    p="${real_home}/$d"
    if [ -d "$p" ]; then
        bwrap_args+=(--ro-bind "$p" "$p")  # agent binary dir, read-only
    fi
done

exec bwrap "${bwrap_args[@]}" -- "$@"
