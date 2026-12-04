#!/usr/bin/env bash
set -euo pipefail

# End-to-end verification:
# 1. Runs warmup (-p "hi" with claude-opus-4-6)
# 2. Runs second turn (--resume <sid> -p "reply ok" with claude-opus-5-5[1m])
# 3. Inspects the session JSONL to confirm:
#    - Turn 1 model is claude-opus-4-6
#    - Turn 2 model is claude-opus-5-5
#    - System prompt snapshot (shapeHash / Block 1) stayed identical across both turns
#    - Compares Block 1 with a reference interactive 4.6 session if found

REAL_CLAUDE="${CLAUDE_FLUSH_REAL_BIN:-/opt/homebrew/bin/claude}"
WARMUP_MODEL="${CLAUDE_FLUSH_WARMUP_MODEL:-claude-opus-4-6}"
TARGET_MODEL="${CLAUDE_FLUSH_TARGET_MODEL:-claude-opus-5-5[1m]}"
CONFIG_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"

SID="$(uuidgen | tr '[:upper:]' '[:lower:]')"
echo "Test session ID: $SID"
echo "CLAUDE_CONFIG_DIR: $CONFIG_DIR"

echo "Step 1: Warming up with $WARMUP_MODEL..."
env \
  -u ORCA_PANE_KEY \
  -u ORCA_AGENT_PANE \
  -u ORCA_AGENT_HOOK_PORT \
  -u ORCA_AGENT_HOOK_TOKEN \
  -u ORCA_AGENT_HOOK_ENDPOINT \
  "$REAL_CLAUDE" -p "hi" \
  --session-id "$SID" \
  --model "$WARMUP_MODEL" \
  --effort low \
  --system-prompt-snapshot on \
  --output-format json >/dev/null

echo "Step 2: Resuming with $TARGET_MODEL..."
env \
  -u ORCA_PANE_KEY \
  -u ORCA_AGENT_PANE \
  -u ORCA_AGENT_HOOK_PORT \
  -u ORCA_AGENT_HOOK_TOKEN \
  -u ORCA_AGENT_HOOK_ENDPOINT \
  "$REAL_CLAUDE" --resume "$SID" -p "reply with just: ok" \
  --model "$TARGET_MODEL" \
  --effort low \
  --output-format json >/dev/null

echo "Step 3: Inspecting session transcript..."
python3 - "$CONFIG_DIR" "$SID" <<'PY'
import glob, json, os, sys

config_dir, sid = sys.argv[1], sys.argv[2]
matches = glob.glob(os.path.join(config_dir, "projects", "*", f"{sid}.jsonl"))
if not matches:
    print(f"ERROR: session file {sid}.jsonl not found under {config_dir}/projects")
    sys.exit(1)

path = matches[0]
print(f"Found transcript: {path}")

shapes = []
models = []
with open(path, "r", encoding="utf-8") as f:
    for line in f:
        try:
            obj = json.loads(line)
        except Exception:
            continue
        if obj.get("type") == "api-request-shape":
            sys_blocks = obj.get("shape", {}).get("system", [])
            block1 = sys_blocks[1].get("text", "") if len(sys_blocks) > 1 else ""
            shapes.append((obj.get("shapeHash"), len(sys_blocks), len(block1), block1))
        elif obj.get("type") == "assistant":
            m = (obj.get("message") or {}).get("model")
            if m and (not models or models[-1] != m):
                models.append(m)

print("Assistant models observed:", models)
print("api-request-shape entries:", len(shapes))
for idx, (h, nblk, b1len, _) in enumerate(shapes):
    print(f"  [{idx}] shapeHash={h[:16]}... blocks={nblk} block1_len={b1len}")

# Compare block1 against an existing 4.6 session in the same config_dir if present
if shapes:
    test_b1 = shapes[0][3]
    for fpath in sorted(glob.glob(os.path.join(config_dir, "projects", "*", "*.jsonl")), key=os.path.getmtime, reverse=True):
        if os.path.basename(fpath) == f"{sid}.jsonl":
            continue
        ref_b1 = None
        ref_model = None
        with open(fpath, "r", encoding="utf-8") as f:
            for line in f:
                try:
                    o = json.loads(line)
                except Exception:
                    continue
                if o.get("type") == "api-request-shape" and ref_b1 is None:
                    sb = o.get("shape", {}).get("system", [])
                    if len(sb) > 1:
                        ref_b1 = sb[1].get("text", "")
                elif o.get("type") == "assistant" and ref_model is None:
                    ref_model = (o.get("message") or {}).get("model")
                if ref_b1 is not None and ref_model is not None:
                    break
        if ref_model and "4-6" in ref_model and ref_b1 is not None:
            same = (ref_b1 == test_b1)
            print(f"Compare Block 1 with prior 4.6 session ({os.path.basename(fpath)}): identical={same} (ref_len={len(ref_b1)}, test_len={len(test_b1)})")
            break

ok_models = len(models) >= 2 and ("4-6" in models[0]) and ("5-5" in models[1])
ok_shapes = len(shapes) == 1 or (len(shapes) >= 2 and shapes[0][0] == shapes[1][0])
if ok_models and ok_shapes:
    print("PASS: 4.6 system prompt snapshot locked while model switched to 5.5!")
else:
    print("CHECK: unexpected models or shapes above.")
    sys.exit(2)
PY
