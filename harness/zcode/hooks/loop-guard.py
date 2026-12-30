#!/usr/bin/env python3
"""Loop guard for ZCode: deny re-running a Bash command that already failed
>= THRESHOLD times in this session.

Modes:
  record  — called from PostToolUseFailure hook; records a failed command.
  check   — called from PreToolUse hook; exits 2 (deny) if the command already
            failed >= THRESHOLD times, else exits 0 (allow).

State: /tmp/zcode-loop-guard/<session>.json, entries expire after TTL seconds.
"""
import sys, json, os, time, hashlib

STATE_DIR = "/tmp/zcode-loop-guard"
SID = os.environ.get("CLAUDE_SESSION_ID") or os.environ.get("ZCODE_SESSION_ID") or "default"
STATE = os.path.join(STATE_DIR, f"{SID}.json")
TTL = 3600
THRESHOLD = 2  # deny on the 3rd attempt


def cmd_hash(cmd: str) -> str:
    return hashlib.sha1(" ".join(cmd.split()).encode()).hexdigest()[:16]


def load():
    try:
        with open(STATE) as f:
            return json.load(f)
    except Exception:
        return {}


def save(d):
    os.makedirs(STATE_DIR, exist_ok=True)
    tmp = STATE + ".tmp"
    with open(tmp, "w") as f:
        json.dump(d, f)
    os.replace(tmp, STATE)


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else "check"
    try:
        data = json.load(sys.stdin)
    except Exception:
        data = {}
    tool_input = data.get("tool_input") or {}
    cmd = str(tool_input.get("command") or "")
    if not cmd:
        sys.exit(0)
    h = cmd_hash(cmd)
    now = time.time()
    state = {k: v for k, v in load().items() if now - v.get("ts", 0) < TTL}

    if mode == "record":
        e = state.get(h, {"count": 0, "ts": 0})
        e["count"] = int(e.get("count", 0)) + 1
        e["ts"] = now
        e["preview"] = cmd[:80]
        state[h] = e
        save(state)
        sys.exit(0)

    # check
    e = state.get(h)
    if e and int(e.get("count", 0)) >= THRESHOLD:
        sys.stderr.write(
            f"LOOP GUARD: lenh nay da fail {e.get('count')} lan trong session gan day: "
            f"\"{e.get('preview', '')}\". KHONG chay lai y nguyen — loi deterministic. "
            "Doi cach tiep can (doc code lien quan, kiem tra gia dinh) hoac dung va bao cao."
        )
        sys.exit(2)
    sys.exit(0)


if __name__ == "__main__":
    main()
