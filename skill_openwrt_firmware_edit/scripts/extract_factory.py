#!/usr/bin/env python3
"""Extract rootfs squashfs + kernel info from a TP-Link v1 OpenWrt factory .bin.
Usage: extract_factory.py <factory.bin> <outdir>
Header offsets (big-endian): 0x80 kernel_offset, 0x84 kernel_length,
0x88 rootfs_offset, 0x8c rootfs_length.
"""
import os, struct, sys

def main():
    if len(sys.argv) != 3:
        print(__doc__); sys.exit(1)
    src, outdir = sys.argv[1], sys.argv[2]
    d = open(src, 'rb').read()
    magic = struct.unpack_from('>I', d, 0)[0]
    assert magic != 0, 'invalid header magic'
    ko, kl, ro, rl = struct.unpack_from('>IIII', d, 0x80)
    print(f'image={len(d)} bytes, kernel off=0x{ko:x} len={kl}, rootfs off=0x{ro:x} len={rl}')
    os.makedirs(outdir, exist_ok=True)
    open(os.path.join(outdir, 'rootfs.squashfs'), 'wb').write(d[ro:ro+rl])
    open(os.path.join(outdir, 'kernel.bin'), 'wb').write(d[ko:ko+kl])
    print('wrote', os.path.join(outdir, 'rootfs.squashfs'))

if __name__ == '__main__':
    main()
