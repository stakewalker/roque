#!/bin/bash
# ROQUE-PURO QEMU bancada 1GB - testa stack de software antes do hardware RK3229
# KVM se disponivel (rapido); senao TCG puro (lento mas funciona em qqr lugar).
# Uso: ./scripts/run-qemu.sh [--kernel BZ] [--initrd GZ] [--monitor OPT]... [-- QEMU_EXTRA...]
#   Variaveis: ROQUE_KERNEL, ROQUE_INITRD, ROQUE_NO_KVM=1,
#              ROQUE_QEMU_EXTRA="args extras p/ qemu", ROQUE_APPEND="cmdline extra"
# Ex: ./scripts/run-qemu.sh --monitor unix:/tmp/qemu-mon,server,nowait
#     ROQUE_QEMU_EXTRA="-display none" ./scripts/run-qemu.sh
# Forcar emulacao: ROQUE_NO_KVM=1 ./scripts/run-qemu.sh
set -euo pipefail
cd "$(dirname "$0")/.."

KERNEL="${ROQUE_KERNEL:-buildroot/output/images/bzImage}"
INITRD="${ROQUE_INITRD:-buildroot/output/images/rootfs.cpio.gz}"
# shellcheck disable=SC2206
EXTRA=(${ROQUE_QEMU_EXTRA:-})

# args nomeados; resto apos -- vai direto p/ o qemu
while [ $# -gt 0 ]; do
  case "$1" in
    --kernel) KERNEL="$2"; shift 2 ;;
    --initrd) INITRD="$2"; shift 2 ;;
    --monitor) EXTRA+=(-monitor "$2"); shift 2 ;;
    --) shift; while [ $# -gt 0 ]; do EXTRA+=("$1"); shift; done ;;
    -*) echo "opcao desconhecida: $1 (dica: use VAR=... ou -- ARGS)" >&2; exit 1 ;;
    *) # compat: 1o/2o posicional ainda = kernel/initrd
      if [ "$KERNEL" = "buildroot/output/images/bzImage" ]; then KERNEL="$1";
      elif [ "$INITRD" = "buildroot/output/images/rootfs.cpio.gz" ]; then INITRD="$1";
      else EXTRA+=("$1"); fi
      shift ;;
  esac
done

ACCEL_ARGS=(-accel kvm -cpu host)
if [ "${ROQUE_NO_KVM:-0}" = "1" ] || [ ! -c /dev/kvm ]; then
  ACCEL_ARGS=(-accel tcg -cpu qemu64)
fi

if ! command -v qemu-system-x86_64 >/dev/null 2>&1; then
  echo "QEMU nao instalado. Manjaro: sudo pacman -S qemu-system-x86" >&2
  echo "Ubuntu/Debian: sudo apt install qemu-system-x86" >&2
  exit 1
fi

if [ ! -f "$KERNEL" ] || [ ! -f "$INITRD" ]; then
  echo "Imagens Buildroot ainda nao geradas:"
  echo "  esperado: $KERNEL"
  echo "  esperado: $INITRD"
  echo "Gerar com:"
  echo "  ./scripts/setup-buildroot.sh"
  echo "  make -C buildroot roque_qemu_defconfig && make -C buildroot"
  exit 2
fi

# shellcheck disable=SC2086
exec qemu-system-x86_64 \
  -m 1024 -smp 2 "${ACCEL_ARGS[@]}" \
  -kernel "$KERNEL" -initrd "$INITRD" \
  -append "console=ttyS0 quiet loglevel=0 ro ${ROQUE_APPEND:-}" \
  -nographic -no-reboot "${EXTRA[@]}"
