#!/bin/bash
# Roque Linux: build do rootfs rk3229 (ARM Cortex-A7). Kernel+DTB vem de
# scripts/build-kernel.sh (work/boot/), U-Boot de scripts/build-uboot.sh.
# Aqui compila so o rootfs minimo ARM.
# Workarounds de host (tar 1.35, gcc 16) embutidos.
# Uso: ./scripts/build-rk322x.sh
set -euo pipefail
cd "$(dirname "$0")/.."

# 0. .env (segredos locais, gitignored) OPCIONAL: sem ele a imagem sobe
#    so com ethernet DHCP (padrao automatico). Com ele: SSID/PSK/chave
#    SSH/IP fixo opcionais exportados p/ o post-build.sh.
if [ -f .env ]; then
    set -a
    . ./.env
    set +a
fi
if [ -n "${ROQUE_WIFI_SSID:-}" ] && [ -z "${ROQUE_WIFI_PSK:-}" ]; then
    echo "ERRO: ROQUE_WIFI_PSK vazio com SSID definido (rede aberta nao suportada)" >&2
    exit 1
fi
if [ -n "${ROQUE_SSH_KEY:-}" ] && [ ! -s "$ROQUE_SSH_KEY" ]; then
    echo "ERRO: ROQUE_SSH_KEY nao existe/vazio: $ROQUE_SSH_KEY" >&2
    exit 1
fi
for _v in ROQUE_WIFI_IP ROQUE_ETH_IP; do
  _ip="${!_v:-}"
  if [ -n "$_ip" ] && ! [[ "$_ip" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then
    echo "ERRO: $_v com formato invalido: $_ip" >&2
    exit 1
  fi
done
echo "env: SSID='${ROQUE_WIFI_SSID:-}' PSK=*** wifi_ip=${ROQUE_WIFI_IP:-dhcp} eth_ip=${ROQUE_ETH_IP:-dhcp} chave_ssh=${ROQUE_SSH_KEY:+sim}${ROQUE_SSH_KEY:+$(basename "$ROQUE_SSH_KEY")}"

# Arvore separada da x86 (buildroot/): evita misturar toolchains.
if [ ! -d buildroot-arm ]; then
  echo "Extraindo Buildroot p/ buildroot-arm ..."
  tar xf vendor/buildroot-2024.02.tar.xz
  mv buildroot-2024.02 buildroot-arm
fi
ln -sfn ../../configs/roque_rk322x_defconfig buildroot-arm/configs/roque_rk322x_defconfig
ln -sfn ../../board/roque-rk322x buildroot-arm/board/roque-rk322x
make -C buildroot-arm roque_rk322x_defconfig

# consolefont (tools/consolefont.c -> overlay/usr/bin): compila se o
# toolchain do Buildroot ja existir; no primeiro build ele ainda nao
# existe e o boot usa a fonte padrao do fbcon (o build seguinte ja
# inclui o binario). Gerado e gitignored.
CROSS_GCC="buildroot-arm/output/host/bin/arm-buildroot-linux-musleabihf-gcc"
if [ -x "$CROSS_GCC" ]; then
    mkdir -p board/roque-rk322x/overlay/usr/bin
    "$CROSS_GCC" -static -Os -o board/roque-rk322x/overlay/usr/bin/consolefont \
        board/roque-rk322x/tools/consolefont.c
    echo "consolefont compilado."
else
    echo "aviso: toolchain ausente — consolefont nao compilado neste build (rode de novo apos o 1o build)." >&2
fi

# Modulos do kernel (scripts/build-kernel.sh) sao staging gerado:
# sem eles o rootfs sobe sem GPU/VPU/audio/termico (eth+console ok).
mkdir -p board/roque-rk322x/overlay-modules
if ! find board/roque-rk322x/overlay-modules -name '*.ko' -print -quit | grep -q .; then
    echo "aviso: nenhum .ko em overlay-modules — rode scripts/build-kernel.sh antes p/ imagem completa." >&2
fi

exec make -C buildroot-arm HOSTCC="gcc -std=gnu17" HOSTCXX="g++ -std=gnu++17" HOST_TAR_CONF_OPTS="--without-selinux --disable-acl" -j"$(nproc)" "$@"
