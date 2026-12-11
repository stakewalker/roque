#!/usr/bin/env python3
"""Minimal mkimage for U-Boot legacy scripts (no u-boot-tools needed).
Uso: mkimage-script.py boot.cmd boot.scr
Formato: header 64B (IH_MAGIC ..., type=script=6, arch=arm=2, os=linux=5,
comp=none=0) + payload. Igual ao `mkimage -C none -A arm -T script`.
"""
import struct, sys, zlib

IH_MAGIC = 0x27051956
IH_ARCH_ARM = 2
IH_OS_LINUX = 5
IH_TYPE_SCRIPT = 6
IH_COMP_NONE = 0

def main(src, dst):
    with open(src, 'rb') as f:
        data = f.read()
    hdr = struct.pack('>7IBBBB32s',
                      IH_MAGIC,
                      0,  # hcrc preenchido abaixo
                      0,  # time
                      len(data),  # size
                      0,  # load
                      0,  # ep
                      zlib.crc32(data) & 0xffffffff,  # dcrc
                      IH_OS_LINUX, IH_ARCH_ARM, IH_TYPE_SCRIPT, IH_COMP_NONE,
                      b'roque-boot-script'.ljust(32, b'\x00'))
    hdr_crc = zlib.crc32(hdr) & 0xffffffff
    hdr = hdr[:4] + struct.pack('>I', hdr_crc) + hdr[8:]
    with open(dst, 'wb') as f:
        f.write(hdr + data)
    print(f'OK {dst} ({len(data)} bytes script)')

if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
