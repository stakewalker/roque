#!/bin/sh
# ROQUE-PURO post-image rk322x: monta o staging da particao BOOT do SD.
# Fonte unica = rootfs.cpio.gz (o /boot gerado no post-build esta dentro
# dele). A particao LOG do SD fica vazia na fabrica (S60diag usa).
set -e
IMG="$(dirname "${0}")/../.."
BINARIES_DIR="${BINARIES_DIR:-$(cd "$IMG"/buildroot-arm/output/images && pwd)}"
STAGE="$BINARIES_DIR/boot-part"
test -f "$BINARIES_DIR/rootfs.cpio.gz" || { echo "ERRO: rootfs.cpio.gz ausente (rode ./scripts/build-rk322x.sh)" >&2; exit 1; }

rm -rf "$STAGE"
mkdir -p "$STAGE"
( cd "$STAGE" && gzip -dc "$BINARIES_DIR/rootfs.cpio.gz" | cpio --quiet -i 'boot' 'boot/*' )
test -d "$STAGE/boot" || { echo "ERRO: nao achei boot/* no cpio" >&2; exit 1; }
# o initramfs tambem mora dentro de /boot na p1 (extlinux INITRD)
cp -a "$BINARIES_DIR/rootfs.cpio.gz" "$STAGE/boot/rootfs.cpio.gz"
echo "staging p1: $(du -sm "$STAGE/boot" | cut -f1)MB em $STAGE/boot"
ls -la "$STAGE/boot" "$STAGE/boot/dtb" "$STAGE/boot/extlinux" 2>/dev/null
