#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CMD_NAME="${1:-claude46}"
TARGET_LINK="${HOME}/.local/bin/${CMD_NAME}"
LEGACY_LINK="${HOME}/.local/bin/claude"
MARKER_START="# >>> claude-prompt-flush PATH >>>"
MARKER_END="# <<< claude-prompt-flush PATH <<<"

if [[ -L "$TARGET_LINK" ]]; then
  rm "$TARGET_LINK"
  echo "Removed symlink $TARGET_LINK"
else
  echo "No symlink at $TARGET_LINK"
fi

if [[ "$CMD_NAME" != "claude" && -L "$LEGACY_LINK" ]]; then
  legacy_target="$(readlink "$LEGACY_LINK" || true)"
  if [[ "$legacy_target" == "$REPO_DIR/bin/claude" || "$legacy_target" == "$REPO_DIR/bin/claude46" ]]; then
    rm "$LEGACY_LINK"
    echo "Removed legacy symlink $LEGACY_LINK"
  fi
fi

remove_path_block() {
  local rc_file="$1"
  [[ -f "$rc_file" ]] || return 0
  if grep -Fq "$MARKER_START" "$rc_file"; then
    python3 - "$rc_file" "$MARKER_START" "$MARKER_END" <<'PY'
import sys
path, start, end = sys.argv[1], sys.argv[2], sys.argv[3]
with open(path, "r", encoding="utf-8") as f:
    lines = f.readlines()
out = []
skip = False
for line in lines:
    if line.strip() == start:
        skip = True
        continue
    if skip and line.strip() == end:
        skip = False
        continue
    if not skip:
        out.append(line)
with open(path, "w", encoding="utf-8") as f:
    f.writelines(out)
PY
    echo "Removed PATH block from $rc_file"
  fi
}

remove_path_block "${HOME}/.zshrc"
remove_path_block "${HOME}/.zprofile"

echo "Uninstalled."
