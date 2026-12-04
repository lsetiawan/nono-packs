#!/usr/bin/env bash
# nono session_hooks.before script. Runs on the host with host privileges,
# before the sandboxed process starts. It only creates and checks the
# isolated Claude Code config directory; it reads nothing from the workdir.
set -euo pipefail

ensure_private_dir() {
  local dir="$1"

  # Refuse anything that isn't a plain directory owned by this user, so a
  # planted symlink can't redirect the sandbox's writable config directory.
  if [ -L "$dir" ]; then
    printf 'nono claude-untrusted setup: refusing symlink: %s\n' "$dir" >&2
    return 1
  fi

  if [ ! -e "$dir" ]; then
    mkdir -m 700 "$dir" || [ -d "$dir" ] || return 1
  fi

  if [ -L "$dir" ] || [ ! -d "$dir" ] || [ ! -O "$dir" ]; then
    printf 'nono claude-untrusted setup: must be a user-owned directory: %s\n' "$dir" >&2
    return 1
  fi

  chmod 700 "$dir"
}

ensure_private_dir "$HOME/.claude-untrusted"
ensure_private_dir "$HOME/.claude-untrusted/tmp"
