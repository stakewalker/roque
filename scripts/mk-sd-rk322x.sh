#!/bin/bash
# ROQUE: monta roque-rk3229.img — SD com 2 particoes (SEM root; sistema
#   INTERO em RAM via rootfs.cpio.gz = initramfs):
#   p1 BOOT (ext4, label ROQUEBOOT): /boot (zImage, dtb, boot.scr,
#      extlinux.conf, rootfs.cpio.gz) — U-Boot porta boot por extlinux.
#   p2 LOG  (ext4, label ROQUELOG): /log-dev.txt (S60diag) — leia plugando
#      o SD no PC.
# idbloader proprio (setores 64..): U-Boot mainline + TPL nativo + OP-TEE
# (scripts/build-uboot.sh; cai p/ work/boot/u-boot-rockchip.bin se existir).
# label-id MBR FIXO 52514F45 (PARTUUID estavel p1=...-01, p2=...-02).
# Sem root/aqui: fs feitos em arquivos planos (mke2fs do host Buildroot)
# e copiados por dd p/ dentro da imagem.
# Uso: ./scripts/mk-sd-rk322x.sh  (NOME fixo: NAO trocar)
set -euo pipefail
cd "$(dirname "$0")/.."

OUT="roque-rk3229.img"
IDBLOADER="${ROQUE_IDBLOADER:-board/roque-rk322x/ref/idbloader.img}"
[ -f "$IDBLOADER" ] || IDBLOADER="work/boot/u-boot-rockchip.bin"
IMGDIR="buildroot-arm/output/images"
STAGE="$IMGDIR/boot-part"
MKE2FS="buildroot-arm/output/host/sbin/mke2fs"
[ -x "$MKE2FS" ] || MKE2FS="$(command -v mke2fs || true)"

test -f "$IDBLOADER" || { echo "ERRO: $IDBLOADER ausente (build U-Boot mainline)" >&2; exit 1; }
test -f "$STAGE/boot/extlinux/extlinux.conf" || { echo "ERRO: $STAGE/boot ausente (build gera; post-image cria o staging)" >&2; exit 1; }
test -f "$STAGE/boot/rootfs.cpio.gz" || { echo "ERRO: $STAGE/boot/rootfs.cpio.gz ausente" >&2; exit 1; }
test -x "$MKE2FS" || { echo "ERRO: mke2fs ausente (buildroot host-e2fsprogs ou sistema)" >&2; exit 1; }

P1_SECTORS=$(( 64 * 2048 ))    # BOOT: 64MiB (conteudo medido ~24MB na 0.1 + margem)
P2_SECTORS=$(( 16 * 2048 ))    # LOG: 16MiB (so /log-dev.txt)
P1_START=18432                  # segue o idbloader proprio (U-Boot mainline, ~9MiB)
STAGE_BYTES=$(du -sb "$STAGE/boot" | cut -f1)
if [ "$STAGE_BYTES" -gt $(( P1_SECTORS * 512 * 92 / 100 )) ]; then
    echo "ERRO: staging $STAGE_BYTES bytes > 92% da p1 ($(( P1_SECTORS * 512 )) bytes) — aumente P1_SECTORS" >&2
    exit 1
fi
P2_START=$(( P1_START + P1_SECTORS ))
TOTAL=$(( P2_START + P2_SECTORS + 64 ))
echo "p1 BOOT: $(( P1_SECTORS / 2048 ))MiB (setor $P1_START)"
echo "p2 LOG:  $(( P2_SECTORS / 2048 ))MiB (setor $P2_START)"
echo "imagem:  $TOTAL setores ($(( TOTAL / 2048 ))MiB)"

rm -f "$OUT"
dd if=/dev/zero of="$OUT" bs=512 count=0 seek="$TOTAL" status=none

# MBR: label-id FIXO (PARTUUID estavel) + p1 bootable + p2
printf 'label: dos\nlabel-id: 52514F45\nstart=%s, size=%s, type=83, bootable\nstart=%s, size=%s, type=83\n' \
  "$P1_START" "$P1_SECTORS" "$P2_START" "$P2_SECTORS" | sfdisk "$OUT" >/dev/null

# idbloader PROPRIO (U-Boot mainline + OP-TEE + TPL nativo sdram_rk322x.c), setor 64
if [ -f "$IDBLOADER" ]; then
  dd if="$IDBLOADER" of="$OUT" bs=512 seek=64 status=none conv=notrunc
else
  echo "ERRO: $IDBLOADER ausente (build U-Boot mainline)" >&2; exit 1
fi
echo "idbloader: OK (U-Boot mainline, setor 64)"

# p1: fs ext4 flat -> contents do staging (mke2fs -d popula sem mount/root)
TRUNC1="$IMGDIR/.p1.ext4"; TRUNC2="$IMGDIR/.p2.ext4"
rm -f "$TRUNC1"; truncate -s $(( P1_SECTORS * 512 )) "$TRUNC1"
"$MKE2FS" -q -F -t ext4 -L ROQUEBOOT -d "$STAGE" "$TRUNC1"
dd if="$TRUNC1" of="$OUT" bs=512 seek="$P1_START" status=none conv=notrunc
echo "p1 BOOT: OK (label ROQUEBOOT, /boot do staging)"

# p2: fs ext4 flat vazio (S60diag escreve /log-dev.txt la)
rm -f "$TRUNC2"; truncate -s $(( P2_SECTORS * 512 )) "$TRUNC2"
"$MKE2FS" -q -F -t ext4 -L ROQUELOG "$TRUNC2"
dd if="$TRUNC2" of="$OUT" bs=512 seek="$P2_START" status=none conv=notrunc
echo "p2 LOG: OK (label ROQUELOG, vazia)"

# sanity: MBR + SPL + extlinux.conf dentro da p1 (via debugfs, sem mount)
python3 -c "
d=open('$OUT','rb').read()
assert d[510:512]==b'\x55\xaa', 'MBR invalido'
assert b'U-Boot SPL' in d[64*512:8192*512], 'SPL ausente'
print('sanity MBR+SPL OK')
"
"$MKE2FS" --version >/dev/null 2>&1 || true
buildroot-arm/output/host/sbin/debugfs -R "cat boot/extlinux/extlinux.conf" "$TRUNC1" >/dev/null 2>&1 \
  || { echo "ERRO: extlinux.conf nao esta no fs p1" >&2; exit 1; }
echo "sanity extlinux p1: OK"
rm -f "$TRUNC1" "$TRUNC2"
ls -lh "$OUT"
echo "Pronto: grave com dd/Etcher; boot por SD e automatico (login root)."
