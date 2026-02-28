# review-agent-sandbox-lib.sh -- shared setup for sandbox wrappers
#
# Sourced by firejail-review-agent.sh and bwrap-review-agent.sh.
# Not executable on its own.
#
# After sourcing, the following variables are set:
#   topdir       -- repository top-level directory
#   review_dir   -- .git/b4-review/ (writable review output)
#   real_home    -- the user's real HOME
#   sandbox_home -- temporary HOME with only agent auth config
#
# A trap is registered to clean up sandbox_home on exit.

topdir="$(git rev-parse --show-toplevel)"
review_dir="$topdir/.git/b4-review"
mkdir -p "$review_dir"
real_home="${HOME}"

# Create a temporary HOME containing only agent auth config.
# The agent process sees this as $HOME, so ~/.ssh, ~/.gnupg, etc.
# simply do not exist.
mkdir -p "$review_dir/.sandbox"
sandbox_home="$(mktemp -d --tmpdir="$review_dir/.sandbox")"
trap 'rm -rf "$sandbox_home"' EXIT INT TERM

# Copy top-level config files (auth, settings) for known agents.
# Only files under 1 MB are copied -- large session logs and caches
# are skipped since the agent only needs credentials.
for d in \
    .config/cursor .config/Cursor .cursor \
    .config/claude .claude .local/share/claude .local/state/claude \
    .codex \
    .gemini .config/gemini \
; do
    src="${real_home}/$d"
    if [ -d "$src" ]; then
        mkdir -p "$sandbox_home/$d"
        find "$src" -maxdepth 1 -type f -size -1024k \
            -exec cp -a {} "$sandbox_home/$d/" \;
    elif [ -e "$src" ] || [ -L "$src" ]; then
        mkdir -p "$(dirname "$sandbox_home/$d")"
        cp -a "$src" "$sandbox_home/$d"
    fi
done
