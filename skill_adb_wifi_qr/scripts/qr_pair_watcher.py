#!/usr/bin/env python3
"""Watch adb mdns services for the QR pairing service, pair and connect automatically."""
import argparse
import json
import os
import re
import subprocess
import time

DEFAULT_ADB = os.path.expanduser("~/Library/Android/sdk/platform-tools/adb")


def run(cmd, timeout=10):
    try:
        p = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
        return p.returncode, (p.stdout or "") + (p.stderr or "")
    except Exception as exc:  # noqa: BLE001
        return -1, str(exc)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--meta", default="_tmp/adb_qr_pairing.json")
    ap.add_argument("--adb", default=DEFAULT_ADB)
    ap.add_argument("--timeout", type=int, default=240)
    args = ap.parse_args()

    with open(args.meta, encoding="utf-8") as fh:
        meta = json.load(fh)
    service = meta["service"]
    password = meta["password"]
    print(f"watcher start, service={service}", flush=True)

    paired = False
    deadline = time.time() + args.timeout
    while time.time() < deadline and not paired:
        _, out = run([args.adb, "mdns", "services"], timeout=6)
        lines = [l for l in out.splitlines() if "_adb-tls-pairing._tcp" in l]
        if lines:
            print("mdns pairing lines:", lines, flush=True)
            cand = [l for l in lines if service in l] or lines
            line = cand[0]
            m = re.search(r"([0-9]+\.[0-9]+\.[0-9]+\.[0-9]+:\d+)", line)
            if m:
                addr = m.group(1)
                print("attempt pair with", addr, flush=True)
                rc, pair_out = run([args.adb, "pair", addr, password], timeout=35)
                print("pair rc=", rc, "out=", pair_out.strip(), flush=True)
                if rc == 0 and "Successfully paired" in pair_out:
                    paired = True
                    break
        time.sleep(1)

    if not paired:
        print("NO PAIRING SERVICE FOUND / TIMEOUT", flush=True)
        return

    online_re = re.compile(r"^\S+\s+device\b", re.M)
    for _ in range(20):
        _, dv = run([args.adb, "devices", "-l"], timeout=5)
        if online_re.search(dv):
            print("DEVICE ONLINE:\n" + dv, flush=True)
            break
        _, ms = run([args.adb, "mdns", "services"], timeout=5)
        for line in ms.splitlines():
            if "_adb-tls-connect._tcp" in line:
                m = re.search(r"([0-9]+\.[0-9]+\.[0-9]+\.[0-9]+:\d+)", line)
                if m:
                    _, c_out = run([args.adb, "connect", m.group(1)], timeout=12)
                    print("connect", m.group(1), c_out.strip(), flush=True)
        time.sleep(1)
    _, dv = run([args.adb, "devices", "-l"], timeout=5)
    print("FINAL DEVICES:\n" + dv, flush=True)


if __name__ == "__main__":
    main()
