#!/usr/bin/env python3
"""Apple Vision OCR for one or more images via the local vision MCP stdio server.

Usage:
  ocr-extract.py IMAGE [IMAGE...]
  ocr-extract.py --check          # server handshake + which tool names exist

Prints one block per image:
  ### /path/to/img.png
  <extracted text>

Exit codes: 0 ok, 1 server/tool error, 2 usage.
"""
import json
import os
import subprocess
import sys
import time

SERVER = "/Users/admin/.config/opencode/mcp/vision-mcp-server/vision-mcp-server"
TOOL = "ocr_extract_text"
ARGS = {
    "languages": ["vi-VN", "en-US"],
    "recognitionLevel": "accurate",
    "usesLanguageCorrection": False,
}


def rpc(images):
    """Run one stdio session and return {image: text_or_error}."""
    msgs = [
        {
            "jsonrpc": "2.0",
            "id": 1,
            "method": "initialize",
            "params": {
                "protocolVersion": "2024-11-05",
                "capabilities": {},
                "clientInfo": {"name": "ocr-extract", "version": "1.0"},
            },
        },
        {"jsonrpc": "2.0", "method": "notifications/initialized"},
    ]
    for i, img in enumerate(images):
        msgs.append(
            {
                "jsonrpc": "2.0",
                "id": i + 2,
                "method": "tools/call",
                "params": {"name": TOOL, "arguments": {"image": img, **ARGS}},
            }
        )

    proc = subprocess.Popen(
        [SERVER],
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
        text=True,
    )
    try:
        proc.stdin.write("\n".join(json.dumps(m, ensure_ascii=False) for m in msgs) + "\n")
        proc.stdin.flush()
        time.sleep(2)  # server needs a beat before stdin closes
        proc.stdin.close()
        responses = {}
        for line in proc.stdout:
            line = line.strip()
            if not line:
                continue
            try:
                obj = json.loads(line)
            except json.JSONDecodeError:
                continue
            if "id" in obj:
                responses[obj["id"]] = obj
    finally:
        proc.stdout.close()
        proc.wait(timeout=10)

    out = {}
    for i, img in enumerate(images):
        obj = responses.get(i + 2)
        if obj is None:
            out[img] = "ERROR: no response for id %d" % (i + 2)
            continue
        if "error" in obj:
            out[img] = "ERROR: %s" % str(obj["error"])[:300]
            continue
        result = obj.get("result", {})
        texts = [
            c.get("text", "")
            for c in result.get("content", [])
            if c.get("type") == "text"
        ]
        if result.get("isError"):
            out[img] = "ERROR: " + (" ".join(texts)[:300] or "isError=true")
        else:
            out[img] = "\n".join(texts).strip() or "(no text detected)"
    return out


def main() -> int:
    argv = sys.argv[1:]
    if not argv or argv[0] in ("-h", "--help"):
        print(__doc__.strip())
        return 2 if not argv else 0
    if argv[0] == "--check":
        if not os.path.isfile(SERVER):
            print("ERROR: server binary missing:", SERVER)
            return 1
        print("server:", SERVER)
        print("tool:", TOOL, "| args:", json.dumps(ARGS, ensure_ascii=False))
        return 0

    missing = [p for p in argv if not os.path.isfile(p)]
    if missing:
        print("ERROR: no such file: " + ", ".join(missing), file=sys.stderr)
        return 2

    results = rpc(argv)
    bad = 0
    for img in argv:
        print("### " + img)
        text = results[img]
        if text.startswith("ERROR"):
            bad += 1
        print(text)
        print()
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
