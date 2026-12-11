#!/bin/bash
# Roque Linux: baixa as fontes externas pinadas (Buildroot, kernel,
# U-Boot, OP-TEE) p/ work/ e vendor/. Nada de binario de terceiros no
# repo: tudo e obtido aqui, da fonte original, e compilado localmente.
# Uso: ./scripts/fetch-sources.sh
# Requer: curl, git (conferir rede), tar, python3 (OP-TEE/U-Boot binman).
set -euo pipefail
cd "$(dirname "$0")/.."

KERNEL_VER="7.3.8"
BUILDROOT_VER="2024.02"
UBOOT_SHA="3257d2b37be49c8570b31c0f56adfef15671f76b"
OPTEE_SHA="9290528d2cd95a08c972347f0570724842e943ac"

mkdir -p vendor work/src work/kernel-src work/uboot-src

dl() { # url destino sha256-esperado
    if [ ! -f "$2" ]; then
        echo "baixando $1"
        curl -fLO --retry 3 "$1"
        mv -f "$(basename "$1")" "$2"
    fi
    got=$(sha256sum "$2" | cut -d' ' -f1)
    if [ "$got" != "$3" ]; then
        echo "ERRO: sha256 divergente p/ $2" >&2
        echo "  esperado: $3" >&2
        echo "  obtido:   $got" >&2
        exit 1
    fi
    echo "$got  $2"
}

# Buildroot (tarball oficial; setup-buildroot.sh extrai p/ buildroot-arm)
dl "https://buildroot.org/downloads/buildroot-${BUILDROOT_VER}.tar.xz" \
   "vendor/buildroot-${BUILDROOT_VER}.tar.xz" \
   "3e6364c062551e35e72e935dae42b969aa594e407898f2f769a7aaaadf0316af"

# Kernel (tarball oficial kernel.org)
if [ ! -d "work/kernel-src/linux-${KERNEL_VER}" ]; then
    dl "https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-${KERNEL_VER}.tar.xz" \
       "work/src/linux-${KERNEL_VER}.tar.xz" \
       "92e118f37ec9971bb20f91144cc5907fac4af7899f60109681ce2462e0e22eec"
    tar -xf "work/src/linux-${KERNEL_VER}.tar.xz" -C work/kernel-src
fi

# U-Boot (archive do GitHub no commit pinado — mainline, evb-rk3229)
if [ ! -d work/uboot-src/u-boot ]; then
    dl "https://github.com/u-boot/u-boot/archive/${UBOOT_SHA}.tar.gz" \
       "work/src/u-boot-${UBOOT_SHA}.tar.gz" \
       "0c6a06b19462ac73341b60f65ef866793bfebb2cb16c2fcf08bfd238842a293c"
    tar -xzf "work/src/u-boot-${UBOOT_SHA}.tar.gz" -C work/uboot-src
    mv "work/uboot-src/u-boot-${UBOOT_SHA}" work/uboot-src/u-boot
fi

# OP-TEE OS (archive do GitHub no commit pinado)
if [ ! -d work/uboot-src/optee_os ]; then
    dl "https://github.com/OP-TEE/optee_os/archive/${OPTEE_SHA}.tar.gz" \
       "work/src/optee_os-${OPTEE_SHA}.tar.gz" \
       "8de08472e19d3b00ee1141c9b81a7747138a8d6a6c2f8054440a067652a03e47"
    tar -xzf "work/src/optee_os-${OPTEE_SHA}.tar.gz" -C work/uboot-src
    mv "work/uboot-src/optee_os-${OPTEE_SHA}" work/uboot-src/optee_os
fi

# regulatory.db da cfg80211 (staging em vendor/, fora do git):
# 1) copia local de /usr/lib/firmware (pacote linux-firmware do host);
# 2) clone esparso do repositorio oficial; 3) aviso e segue sem ele
# (cfg80211 cai p/ dominio regulatorio mundial — wifi funciona, com
# 2 linhas de erro no dmesg e limites de canal genericos).
if [ ! -f vendor/regulatory.db ]; then
    if [ -f /usr/lib/firmware/regulatory.db ]; then
        cp /usr/lib/firmware/regulatory.db vendor/
        cp /usr/lib/firmware/regulatory.db.p7s vendor/ 2>/dev/null || true
        echo "regulatory.db: copiado de /usr/lib/firmware"
    elif git clone -q --depth 1 --sparse \
        https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git \
        work/linux-firmware-sparse 2>/dev/null; then
        git -C work/linux-firmware-sparse sparse-checkout set \
            regulatory.db regulatory.db.p7s 2>/dev/null || true
        cp work/linux-firmware-sparse/regulatory.db* vendor/ 2>/dev/null || true
        rm -rf work/linux-firmware-sparse
        echo "regulatory.db: obtido do linux-firmware oficial"
    else
        echo "aviso: regulatory.db nao obtido — imagem saira sem ele (ver README)" >&2
    fi
fi

echo "OK: fontes em vendor/ e work/src|kernel-src|uboot-src (conferir sha256 acima)."
echo "Python: OP-TEE e binman precisam de pyelftools — instale com:"
echo "  python3 -m pip install --target /tmp/opencode/pylibs pyelftools swig"
echo "  export PYTHONPATH=/tmp/opencode/pylibs SWIG_LIB=/tmp/opencode/pylibs/swig/data/share/swig/4.5.1"
