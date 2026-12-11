#!/bin/bash
# Roque Linux: U-Boot proprio (evb-rk3229) + OP-TEE -> work/boot/.
# TPL NATIVO (drivers/ram/rockchip/sdram_rk322x.c): NAO passar
# ROCKCHIP_TPL ao binman — o build usa o tpl em C do proprio U-Boot.
# Uso: ./scripts/build-uboot.sh   (rode fetch-sources.sh antes;
# teste do warm reboot depende disto + kernel prio CRU 200, ver
# board/roque-rk322x/patches/ e patches-uboot/)
set -euo pipefail
cd "$(dirname "$0")/.."

CROSS="${CROSS_COMPILE:-$(pwd)/buildroot-arm/output/host/bin/arm-buildroot-linux-musleabihf-}"
test -x "${CROSS}gcc" || { echo "ERRO: cross gcc nao encontrado: ${CROSS}gcc" >&2; exit 1; }
test -d work/uboot-src/u-boot || { echo "ERRO: rode ./scripts/fetch-sources.sh antes" >&2; exit 1; }

export PYTHONPATH="${PYTHONPATH:-/tmp/opencode/pylibs}"
export SWIG_LIB="${SWIG_LIB:-/tmp/opencode/pylibs/swig/data/share/swig/4.5.1}"
export PATH="/tmp/opencode/pylibs/bin:$PATH"
export PKG_CONFIG_PATH="${PKG_CONFIG_PATH:-/usr/lib/openssl-3/pkgconfig}"

OT="$PWD/work/uboot-src/optee_os"
echo "== OP-TEE (PLATFORM=rockchip FLAVOR=rk322x) =="
make -C "$OT" O="$PWD/work/optee-out" PLATFORM=rockchip PLATFORM_FLAVOR=rk322x \
    CROSS_COMPILE="$CROSS" -j"$(nproc)"
TEEBIN="$(find "$PWD/work/optee-out" -name tee.bin -path '*core*' | head -1)"
test -n "$TEEBIN" || { echo "ERRO: tee.bin nao gerado" >&2; exit 1; }
cp "$TEEBIN" work/uboot-src/u-boot/tee.bin

UB="$PWD/work/uboot-src/u-boot"
echo "== U-Boot evb-rk3229 (baud 115200, TEE local, tpl nativo) =="
make -C "$UB" CROSS_COMPILE="$CROSS" evb-rk3229_defconfig
(cd "$UB" && ./scripts/config --set-val BAUDRATE 115200)
# Patch local (pre-reset DDR p/ warm reboot) se ainda nao aplicado
P="$PWD/board/roque-rk322x/patches-uboot/warmreset-native-tpl-prereset.patch"
if patch -d "$UB" -p1 --dry-run -s < "$P" 2>/dev/null; then
    patch -d "$UB" -p1 -s < "$P"
    echo "patch uboot aplicado: warmreset-native-tpl-prereset.patch"
fi
make -C "$UB" CROSS_COMPILE="$CROSS" \
    HOSTCC="gcc -std=gnu17" HOSTCXX="g++ -std=gnu++17" \
    TEE=tee.bin BINMAN_DEBUG=1 -j"$(nproc)" || \
make -C "$UB" CROSS_COMPILE="$CROSS" \
    HOSTCC="gcc -std=gnu17" HOSTCXX="g++ -std=gnu++17" \
    TEE=tee.bin BINMAN_DEBUG=1 -j1

mkdir -p work/boot
cp "$UB/u-boot-rockchip.bin" work/boot/u-boot-rockchip.bin
echo "OK: work/boot/u-boot-rockchip.bin (mk-sd-rk322x.sh usa este ou ref/idbloader.img)"
