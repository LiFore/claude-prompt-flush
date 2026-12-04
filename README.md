# claude-prompt-flush (`claude46`)

Standalone `claude46` command for Claude Code (`>= 2.1.332`) tailored for **Orca** and terminal use, leaving the original `claude` command untouched.

On a new interactive `claude46` session, it runs a fast warmup turn (`-p "hi"`, `--effort low`) on `claude-opus-4-6` with `--system-prompt-snapshot on` to lock the Opus 4.6 system prompt snapshot, then `exec`s `claude --resume <sid> --model claude-opus-5-5[1m]` with all original arguments.

## Key Features

- **Standalone command (`claude46`)**: Leaves your system `claude` binary completely untouched; run `claude46` whenever you want the Opus 4.6 system prompt snapshot with Opus 5.5.
- **Orca-safe warmup**:
  - Mirrors system-prompt-affecting flags (including Orca's `--plugin-dir` and `--dangerously-skip-permissions`) into the warmup turn.
  - Unsets `ORCA_PANE_KEY`, `ORCA_AGENT_PANE`, and `ORCA_AGENT_HOOK_*` during warmup so Orca's pane status/hooks do not flicker on `"hi"`.
  - Reuses caller-provided `--session-id` if present.
  - Falls back gracefully to normal `claude` launch if warmup fails.
- **Smart passthrough**: Passes through subcommands (`auth`, `mcp`, `doctor`, etc.), `--resume`, `--continue`, `-p/--print`, `--bare`, `--worktree`, `--system-prompt*`, and explicit non-5.5 `--model` calls untouched.
- **No proxy / ToS-safe**: Pure official CLI flags only.

## Install / Uninstall

```bash
./install.sh              # installs 'claude46' (default)
./install.sh my-cmd       # or install under a custom command name
./uninstall.sh            # uninstalls 'claude46'
```

`install.sh` symlinks `bin/claude46` to `~/.local/bin/claude46`, removes any legacy `~/.local/bin/claude` symlink from this repo, and ensures `$HOME/.local/bin` is in `PATH` in `~/.zshrc` and `~/.zprofile`.

## Verification

```bash
./verify.sh
```

## Environment Variables

| Variable | Default | Description |
| --- | --- | --- |
| `CLAUDE_PROMPT_FLUSH` | `1` | Set to `0` / `off` to temporarily bypass the wrapper |
| `CLAUDE_FLUSH_WARMUP_MODEL` | `claude-opus-4-6` | Model used for the warmup snapshot turn |
| `CLAUDE_FLUSH_TARGET_MODEL` | `claude-opus-5-5[1m]` | Model used when resuming (if `--model` not passed) |
| `CLAUDE_FLUSH_WARMUP_EFFORT` | `low` | Effort level for the warmup turn |
| `CLAUDE_FLUSH_DEBUG` | `0` | Set to `1` to log wrapper decisions to stderr |
| `CLAUDE_FLUSH_REAL_BIN` | auto-detected | Explicit path to the real `claude` binary |
