#!/usr/bin/env python3
"""Replace rootfs squashfs inside a TP-Link v1 OpenWrt factory .bin.
Usage: pack_factory.py <orig_factory.bin> <new.squashfs> <out.bin>
Updates header rootfs_length (big-endian at 0x8c) and pads the rest with zeros;
kernel and header hw id/model fields stay untouched.
"""
import os, struct, sys

def main():
    if len(sys.argv) != 4:
        print(__doc__); sys.exit(1)
    orig_path, sqfs_path, out_path = sys.argv[1:]
    orig = bytearray(open(orig_path, 'rb').read())
    new = open(sqfs_path, 'rb').read()
    ro, rl = struct.unpack_from('>II', orig, 0x88)
    maxlen = len(orig) - ro
    print(f'rootfs offset=0x{ro:x} old_len=0x{rl:x} new_len=0x{len(new):x} max={maxlen}')
    if len(new) > maxlen:
        raise SystemExit(f'ERROR: new squashfs too big: {len(new)} > {maxlen}')
    out = bytearray(orig)
    out[ro:ro+len(new)] = new
    out[ro+len(new):] = b'\x00' * (len(orig) - ro - len(new))
    struct.pack_into('>I', out, 0x8c, len(new))
    open(out_path, 'wb').write(out)
    print(f'wrote {out_path} ({len(out)} bytes)')

if __name__ == '__main__':
    main()
