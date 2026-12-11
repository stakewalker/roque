# Extra opcional: Wi-Fi embutido SSV6x5x

Algumas TV-boxes RK3229 (como a MXQ de referência) têm um chip Wi-Fi
SSV6x5x interno (SDIO `3030:3030`, ROM id SSV6006). Ele **não** vem na
imagem padrão: o driver é código aberto, mas o firmware é um binário
proprietário da SSV sem licença de redistribuição verificável — por
isso ele é obtido **por você, direto da fonte**, nunca pelo git.

Sem este extra o sistema sobe normalmente pela **Ethernet com DHCP**
automático. Com ele, o Wi-Fi assocía na rede que você configurar no
`.env` (SSID/PSK; IP via DHCP por padrão, estático só se você definir).

## Licenças envolvidas

- Driver `ssv6x5x`: GPL-3.0-or-later, copyright iComm-semi Ltd.,
  port para kernels 6.x+ mantido em
  [cdhigh/armbian_sv6256p](https://github.com/cdhigh/armbian_sv6256p)
  (commit pinado no script de build).
- Firmware `ssv6x5x-sw.bin`: binário proprietário da SSV, distribuído
  dentro do repositório acima pelo mantenedor do port. Ao rodar o
  script você baixa esse repositório e assume a responsabilidade
  sobre o uso do firmware na sua máquina/box.

## Passo a passo

Pré-requisitos: fontes obtidas (`./scripts/fetch-sources.sh`), kernel
compilado (`./scripts/build-kernel.sh`) e toolchain do Buildroot
presente (primeiro `./scripts/build-rk322x.sh`).

```bash
ROQUE_WIFI_BUILD=1 ./extras/wifi-ssv6x5x/build-wifi.sh
# configure a rede no .env (copie de .env.example):
#   ROQUE_WIFI_SSID=MinhaRede
#   ROQUE_WIFI_PSK=...
#   ROQUE_WIFI_IP=            (vazio = DHCP)
./scripts/build-rk322x.sh
./scripts/mk-sd-rk322x.sh
```

O script clona o driver no commit pinado, aplica
`board/roque-rk322x/patches-ssv6x5x/` (matching do chip SSV6006 +
compatibilidade com o kernel 7.3), compila o `.ko` contra o nosso
kernel e copia driver + `ssv6x5x-sw.bin` + `ssv6x5x-wifi.cfg` para o
staging de módulos do rootfs.

### Manual (sem o script)

1. Clone o repositório do driver (link acima) no commit pinado.
2. Aplique, nessa ordem: `SSV6006.patch`, `ssv6x5x-kernel73-compat.patch`.
3. Compile: `make KSRC=<kernel> ARCH=arm CROSS_COMPILE=<gcc> M=$PWD KBUILD_MODPOST_WARN=1`
4. Copie `ssv6x5x.ko` para
   `board/roque-rk322x/overlay-modules/usr/lib/modules/7.3.8-current-rockchip/kernel/drivers/net/wireless/ssv6x5x/`
   e `ssv6x5x-sw.bin` + `ssv6x5x-wifi.cfg` para
   `board/roque-rk322x/overlay-modules/usr/lib/firmware/`.
5. Rode `depmod -b board/roque-rk322x/overlay-modules 7.3.8-current-rockchip` se tiver depmod.

## Verificando na box

```bash
lsmod | grep ssv          # driver carregado pelo S05modules
iw dev wlan0 link         # associado (Connected to ...)
ip addr                   # endereco obtido (DHCP ou fixo)
cat /tmp/net-status.txt   # log do S40net (e /mnt/log/netfix.txt na p2)
```

---

**EN:** The SSV6x5x in-box Wi-Fi needs a proprietary firmware blob, so
it is an opt-in extra: run `ROQUE_WIFI_BUILD=1
./extras/wifi-ssv6x5x/build-wifi.sh` to fetch the driver (GPL, pinned
commit) and firmware from the upstream repo, build against the Roque
kernel, and stage everything into the rootfs. Without it the system
boots the system with ethernet+DHCP only. See above (pt-BR) for the full step-by-step.
