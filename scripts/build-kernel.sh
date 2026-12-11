#!/bin/bash
# Roque Linux: kernel proprio rk3229 -> work/boot/ + modulos p/ overlay.
# Uso: ./scripts/build-kernel.sh   (rode fetch-sources.sh antes)
# Saida: work/boot/zImage, work/boot/rk322x-box.dtb e
#        board/roque-rk322x/overlay-modules/usr/lib/modules/<ver>/
#        (staging gerado, gitignored — o rootfs consome via overlay).
set -euo pipefail
cd "$(dirname "$0")/.."

KSRC="work/kernel-src/linux-7.3.8"
CROSS="${CROSS_COMPILE:-}"
if [ -z "$CROSS" ]; then
    CROSS="$(pwd)/buildroot-arm/output/host/bin/arm-buildroot-linux-musleabihf-"
fi
test -x "${CROSS}gcc" || { echo "ERRO: cross gcc nao encontrado: ${CROSS}gcc (rode o build do Buildroot ao menos ate o toolchain, ou ajuste CROSS_COMPILE)" >&2; exit 1; }
test -d "$KSRC" || { echo "ERRO: $KSRC ausente (rode ./scripts/fetch-sources.sh)" >&2; exit 1; }

cp configs/kernel-rk3229.config "$KSRC/.config"
# Patches locais do projeto (idempotente: aplica so os nao aplicados)
for p in board/roque-rk322x/patches/*.patch; do
    if patch -d "$KSRC" -p1 --dry-run -s < "$p" 2>/dev/null; then
        echo "aplicando $p"
        patch -d "$KSRC" -p1 -s < "$p"
    else
        echo "aviso: patch nao aplicou limpo (ja aplicado?): $p" >&2
    fi
done

make -C "$KSRC" ARCH=arm CROSS_COMPILE="$CROSS" \
    HOSTCC="gcc -std=gnu17" HOSTCXX="g++ -std=gnu++17" olddefconfig
make -C "$KSRC" ARCH=arm CROSS_COMPILE="$CROSS" \
    HOSTCC="gcc -std=gnu17" HOSTCXX="g++ -std=gnu++17" \
    zImage modules -j"$(nproc)"

mkdir -p work/boot
cp "$KSRC/arch/arm/boot/zImage" work/boot/zImage

# DTB a partir da fonte versionada (dtc do proprio build do kernel)
DTC="$KSRC/scripts/dtc/dtc"
[ -x "$DTC" ] || DTC="$(command -v dtc)"
"$DTC" -I dts -O dtb -o work/boot/rk322x-box.dtb \
    board/roque-rk322x/ref/boot/rk322x-box.dts

# Modulos: staging limpo a cada build (rsync de overlay nao apaga antigo)
VER="7.3.8-current-rockchip"
STAGE="board/roque-rk322x/overlay-modules/usr/lib/modules"
rm -rf "$STAGE"
make -C "$KSRC" ARCH=arm CROSS_COMPILE="$CROSS" \
    HOSTCC="gcc -std=gnu17" HOSTCXX="g++ -std=gnu++17" \
    modules_install INSTALL_MOD_PATH="$(pwd)/work/modstage" INSTALL_MOD_STRIP=1
mkdir -p "$STAGE"
cp -a "work/modstage/lib/modules/${VER}" "$STAGE/"
# regulatory.db da cfg80211 (fetch-sources baixa p/ vendor/; nao versionar)
if [ -f vendor/regulatory.db ]; then
    mkdir -p "$STAGE/../firmware"
    cp vendor/regulatory.db* "$STAGE/../firmware/"
fi
if command -v depmod >/dev/null; then
    # raiz do depmod: contem lib/modules/<ver> (nosso staging usa usr/lib)
    depmod -b board/roque-rk322x/overlay-modules/usr "$VER" 2>/dev/null || \
        echo "aviso: depmod falhou — modules.dep do modules_install foi mantido" >&2
fi
echo "OK: work/boot/zImage + rk322x-box.dtb; modulos em $STAGE/${VER}"
