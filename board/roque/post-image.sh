#!/bin/sh
# ROQUE post-image: gera imagem QEMU 1GB (fase 1)
set -e
echo "ROQUE post-image OK. Teste: qemu-system-x86_64 -m 1024 -kernel bzImage -initrd rootfs.cpio.gz -append 'console=ttyS0 quiet loglevel=0 ro' -nographic"
