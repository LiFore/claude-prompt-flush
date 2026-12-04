#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CMD_NAME="${1:-claude46}"
WRAPPER_SRC="$REPO_DIR/bin/claude46"
TARGET_DIR="${HOME}/.local/bin"
TARGET_LINK="${TARGET_DIR}/${CMD_NAME}"
LEGACY_LINK="${TARGET_DIR}/claude"

MARKER_START="# >>> claude-prompt-flush PATH >>>"
MARKER_END="# <<< claude-prompt-flush PATH <<<"

chmod +x "$WRAPPER_SRC"
mkdir -p "$TARGET_DIR"

if [[ -e "$TARGET_LINK" && ! -L "$TARGET_LINK" ]]; then
  echo "ERROR: $TARGET_LINK exists and is not a symlink. Refusing to overwrite." >&2
  exit 1
fi

ln -sf "$WRAPPER_SRC" "$TARGET_LINK"
echo "Linked $TARGET_LINK -> $WRAPPER_SRC"

# Clean up legacy claude wrapper symlink if it still points into this repo
if [[ "$CMD_NAME" != "claude" && -L "$LEGACY_LINK" ]]; then
  legacy_target="$(readlink "$LEGACY_LINK" || true)"
  if [[ "$legacy_target" == "$REPO_DIR/bin/claude" || "$legacy_target" == "$REPO_DIR/bin/claude46" ]]; then
    rm "$LEGACY_LINK"
    echo "Removed legacy symlink $LEGACY_LINK -> $legacy_target (restored original 'claude')"
  fi
fi

ensure_path_prepend() {
  local rc_file="$1"
  [[ -f "$rc_file" ]] || touch "$rc_file"

  if grep -Fq "$MARKER_START" "$rc_file"; then
    echo "PATH block already present in $rc_file"
    return 0
  fi

  cat >> "$rc_file" <<EOF

$MARKER_START
export PATH="\$HOME/.local/bin:\$PATH"
$MARKER_END
EOF
  echo "Added PATH prepend block to $rc_file"
}

ensure_path_prepend "${HOME}/.zshrc"
ensure_path_prepend "${HOME}/.zprofile"

echo ""
echo "Installed '${CMD_NAME}'! Open a new terminal/pane (or run 'source ~/.zshrc') to use it."
echo "Original 'claude' command remains untouched."
echo "To temporarily bypass flush: CLAUDE_PROMPT_FLUSH=0 ${CMD_NAME}"
echo "To debug wrapper decisions: CLAUDE_FLUSH_DEBUG=1 ${CMD_NAME}"
