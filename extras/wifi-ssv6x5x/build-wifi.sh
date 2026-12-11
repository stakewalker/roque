#!/bin/bash
# Roque Linux extra: Wi-Fi embutido SSV6x5x (chip 3030:3030 / SSV6006).
# Baixa o driver DO REPO ORIGINAL (cdhigh/armbian_sv6256p, commit pinado),
# aplica os patches do projeto, compila contra o nosso kernel e coloca
# driver+firmware no staging do rootfs. O firmware e binario proprietario
# da SSV: quem baixa e voce, direto da fonte — nada dele vai p/ o git.
# Uso: ROQUE_WIFI_BUILD=1 ./extras/wifi-ssv6x5x/build-wifi.sh
set -euo pipefail
cd "$(dirname "$0")/../.."

SRC_SHA="d0c7c5a966e520ece255e5b4d68d1c744e957c3e"
SRC="work/wifi-ssv6x5x-src"
KSRC="work/kernel-src/linux-7.3.8"
CROSS="${CROSS_COMPILE:-$(pwd)/buildroot-arm/output/host/bin/arm-buildroot-linux-musleabihf-}"
STAGE_MOD="board/roque-rk322x/overlay-modules/usr/lib/modules/7.3.8-current-rockchip/kernel/drivers/net/wireless/ssv6x5x"
STAGE_FW="board/roque-rk322x/overlay-modules/usr/lib/firmware"

cat <<'EOF'
Extra Wi-Fi SSV6x5x — leia antes:
- Driver: codigo-fonte GPL-3.0-or-later (iComm-semi, port cdhigh p/
  kernels 6.x+), obtido do repositorio original no commit pinado.
- Firmware ssv6x5x-sw.bin: binario proprietario da SSV, vem no mesmo
  repositorio upstream. Este script baixa o repo p/ voce, na sua
  maquina, por decisao sua. Nada do firmware e versionado no Roque.
Para prosseguir, exporte ROQUE_WIFI_BUILD=1.
EOF
[ "${ROQUE_WIFI_BUILD:-}" = "1" ] || { echo "abortado: defina ROQUE_WIFI_BUILD=1 p/ confirmar" >&2; exit 1; }

test -d "$KSRC" || { echo "ERRO: $KSRC ausente (rode scripts/fetch-sources.sh e scripts/build-kernel.sh antes)" >&2; exit 1; }
test -x "${CROSS}gcc" || { echo "ERRO: cross gcc nao encontrado: ${CROSS}gcc" >&2; exit 1; }

if [ ! -d "$SRC/.git" ]; then
    rm -rf "$SRC"
    git clone -q https://github.com/cdhigh/armbian_sv6256p "$SRC"
fi
git -C "$SRC" checkout -q "$SRC_SHA"
echo "driver: $(git -C "$SRC" rev-parse --short HEAD) (pinado)"

for p in board/roque-rk322x/patches-ssv6x5x/*.patch; do
    if patch -d "$SRC" -p1 --dry-run -s < "$p" 2>/dev/null; then
        patch -d "$SRC" -p1 -s < "$p"
        echo "aplicado: $p"
    else
        echo "aviso: patch nao aplicou limpo (ja aplicado?): $p" >&2
    fi
done

ROOT="$(pwd)"
# O Makefile do driver usa $(PWD) nos recipes: rodar de dentro do src
(cd "$SRC" && make KSRC="$ROOT/$KSRC" ARCH=arm CROSS_COMPILE="$CROSS" \
    M="$PWD" KBUILD_MODPOST_WARN=1)

test -f "$SRC/ssv6x5x.ko" || { echo "ERRO: ssv6x5x.ko nao gerado" >&2; exit 1; }
test -f "$SRC/ssv6x5x-sw.bin" || { echo "ERRO: firmware ausente no upstream: ssv6x5x-sw.bin" >&2; exit 1; }
test -f "$SRC/ssv6x5x-wifi.cfg" || { echo "ERRO: ssv6x5x-wifi.cfg ausente no upstream" >&2; exit 1; }

mkdir -p "$STAGE_MOD" "$STAGE_FW"
cp "$SRC/ssv6x5x.ko" "$STAGE_MOD/"
"${CROSS}strip" --strip-unneeded "$STAGE_MOD/ssv6x5x.ko" 2>/dev/null || true
cp "$SRC/ssv6x5x-sw.bin" "$SRC/ssv6x5x-wifi.cfg" "$STAGE_FW/"
if command -v depmod >/dev/null; then
    # raiz correta: depmod -b <raiz> procura <raiz>/lib/modules/<ver>
    depmod -b board/roque-rk322x/overlay-modules/usr 7.3.8-current-rockchip || {
        echo "ERRO: depmod falhou — ssv6x5x nao sera encontrado pelo modprobe" >&2; exit 1; }
    grep -q ssv6x5x board/roque-rk322x/overlay-modules/usr/lib/modules/7.3.8-current-rockchip/modules.dep || {
        echo "ERRO: ssv6x5x fora do modules.dep apos depmod" >&2; exit 1; }
fi
echo "OK: driver+firmware no staging. Rode ./scripts/build-rk322x.sh e gere a imagem."
