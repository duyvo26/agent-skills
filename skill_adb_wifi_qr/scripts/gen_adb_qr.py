#!/usr/bin/env python3
"""Generate ADB Wi-Fi QR pairing PNG + metadata for Android Studio-style QR pairing."""
import argparse
import json
import os
import random
import string

import qrcode


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out-dir", default="_tmp", help="Directory for PNG + JSON metadata")
    ap.add_argument("--service", default=None, help="Override pairing service name")
    ap.add_argument("--password", default=None, help="Override pairing password")
    args = ap.parse_args()

    os.makedirs(args.out_dir, exist_ok=True)
    alnum = string.ascii_letters + string.digits
    service = args.service or ("studio-" + "".join(random.choice(alnum + "-") for _ in range(10)))
    password = args.password or "".join(random.choice(alnum) for _ in range(12))
    payload = f"WIFI:T:ADB;S:{service};P:{password};;"

    qr = qrcode.QRCode(
        error_correction=qrcode.constants.ERROR_CORRECT_M,
        box_size=12,
        border=4,
    )
    qr.add_data(payload)
    qr.make(fit=True)
    png_path = os.path.join(args.out_dir, "adb_qr_pairing.png")
    qr.make_image(fill_color="black", back_color="white").save(png_path)

    meta_path = os.path.join(args.out_dir, "adb_qr_pairing.json")
    with open(meta_path, "w", encoding="utf-8") as fh:
        json.dump(
            {"service": service, "password": password, "payload": payload, "png": png_path},
            fh,
            indent=2,
        )
    print(json.dumps({"png": os.path.abspath(png_path), "meta": os.path.abspath(meta_path), "service": service}, ensure_ascii=False))


if __name__ == "__main__":
    main()
