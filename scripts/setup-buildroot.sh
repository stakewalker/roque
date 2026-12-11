#!/bin/bash
# ROQUE: prepara arvore Buildroot a partir do tarball vendored (offline).
# Uso: ./scripts/setup-buildroot.sh
set -euo pipefail
cd "$(dirname "$0")/.."

TARBALL="vendor/buildroot-2024.02.tar.xz"
test -f "$TARBALL" || { echo "ERRO: $TARBALL ausente" >&2; exit 1; }

if [ ! -d buildroot ]; then
  echo "Extraindo $TARBALL ..."
  tar xf "$TARBALL"
  mv buildroot-2024.02 buildroot
fi

# Nomes relativos ao Buildroot apontando p/ nossa arvore (rastreada em git):
ln -sfn ../../configs/roque_qemu_defconfig buildroot/configs/roque_qemu_defconfig
ln -sfn ../../board/roque buildroot/board/roque
ln -sfn ../../board/roque-rk322x buildroot/board/roque-rk322x
echo "OK: buildroot/ pronto (symlinks roque_* criados)."
