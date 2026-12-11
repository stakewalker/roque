# Roque Linux

Uma distribuição Linux mínima para TV-boxes com SoC Rockchip RK3229
(MXQ e similares) — daquelas esquecidas na gaveta depois que o
software de fábrica parou de receber suporte.

A ideia é simples: dar um segundo turno a esse hardware. O sistema
boota do cartão SD, roda **inteiro em RAM** (initramfs, zero swap),
sobe com console root direto no HDMI/serial e deixa a rede no
automático (Ethernet com DHCP). É uma base enxuta para testar
scripts, serviços leves e software local na TV, sem depender de um
PC dedicado nem de imagem pronta de terceiros.

Escopo atual: **apenas RK3229 testado no hardware**. Outras placas
RK322x podem funcionar, mas não estão validadas — `docs/hardware/`
diz o que foi verificado, como, e o que ainda falta confirmar.

## O que funciona (validado no hardware)

- Kernel próprio Linux 7.3.8 (config em `configs/kernel-rk3229.config`)
  com 4 CPUs, cpufreq e driver cpuidle próprio (o PSCI de CPU suspend
  deste firmware não retorna — ver limitações)
- HDMI 1080p com console grande (fonte Terminus 16×32) e serial
  115200 na `ttyS2`
- Rede: Ethernet DHCP automática; SSH na porta 3229 só com chave
- Wi-Fi embutido SSV6x5x **como extra opcional** (firmware proprietário
  obtido por você — ver `extras/wifi-ssv6x5x/`)
- GPU lima, VPU (hantro/vdec/rga), áudio HDMI/analógico/SPDIF, USB,
  receptor de infravermelho, watchdog, sensor de temperatura
- Logs de diagnóstico em RAM e na partição LOG do SD (legíveis no PC
  sem SSH)
- Warm reboot via SSH funcionando (reset global do CRU, não SMC)

## Limitações conhecidas

- Sem ambiente gráfico: console de texto no HDMI/serial.
- O Wi-Fi embutido depende do extra com firmware proprietário
  (Ethernet funciona sem ele, de primeira).
- Boot é por cartão SD. A flash interna varia (NAND numa unidade,
  eMMC noutra) e não é alvo de instalação por enquanto; se uma ROM
  quebrada travar antes do SD, o sintoma é tela preta com/sem cartão.
- Bluetooth: **a confirmar** (nenhum adapter observado na unidade de
  referência).
- Cada unidade de MXQ pode ter variantes de placa/flash; DTB errado
  = tela preta. O DTS versionado é o da unidade de referência.

## Como compilar

Requisitos: host Linux x86_64 com ferramentas usuais (`curl`, `git`,
`tar`, `python3`, compiladores). A árvore de build gerada passa de
10 GB. Um host ARM com cross-compiler equivalente também serve
(`CROSS_COMPILE` ajustável nos scripts).

```bash
./scripts/fetch-sources.sh        # Buildroot, kernel, U-Boot, OP-TEE pinados
./scripts/setup-buildroot.sh      # extrai Buildroot (x86/QEMU)
# toolchain do Buildroot (build-rk322x.sh gera buildroot-arm na 1a vez;
# o alvo toolchain deixa o cross-compiler pronto p/ kernel/U-Boot):
tar xf vendor/buildroot-2024.02.tar.xz && mv buildroot-2024.02 buildroot-arm
ln -sfn ../../configs/roque_rk322x_defconfig buildroot-arm/configs/
ln -sfn ../../board/roque-rk322x buildroot-arm/board/
make -C buildroot-arm roque_rk322x_defconfig
make -C buildroot-arm HOSTCC="gcc -std=gnu17" HOSTCXX="g++ -std=gnu++17" \
     HOST_TAR_CONF_OPTS="--without-selinux --disable-acl" toolchain -j"$(nproc)"
./scripts/build-kernel.sh         # kernel + DTB + modulos -> work/boot, staging
./scripts/build-uboot.sh          # U-Boot + OP-TEE (TPL nativo) -> work/boot
ROQUE_WIFI_BUILD=1 ./extras/wifi-ssv6x5x/build-wifi.sh   # opcional: Wi-Fi embutido
./scripts/build-rk322x.sh         # rootfs completo
./scripts/mk-sd-rk322x.sh         # gera roque-rk3229.img
```

Configuração local opcional em `.env` (copie de `.env.example`,
**nunca** commite o real): SSID/PSK do Wi-Fi, IP fixo opcional e o
caminho da sua chave pública de SSH. Sem `.env`, a imagem sobe só
com Ethernet DHCP e console local.

## Como gravar

Baixe a imagem da [última release](releases/latest/download/roque-linux-0.1.img.xz)
e confira o SHA-256 publicado na página da release. Grave num cartão
SD (apaga o cartão):

```bash
xz -dk roque-linux-0.1.img.xz
sudo dd if=roque-linux-0.1.img of=/dev/sdX bs=4M conv=fsync status=progress
```

(Ajuste `sdX` para o seu leitor — confira com `lsblk`.) Boot por SD
é automático; login é root direto no console. Com SSH configurado no
build: `ssh -p 3229 root@<ip-da-box>` com a chave correspondente.

## Estrutura

```
configs/      defconfigs (Buildroot/kernel) — o sistema
scripts/      fetch e builds (fontes, kernel, U-Boot, rootfs, imagem SD)
board/        overlay do rootfs, patches, DTS, post-build/post-image
extras/       Wi-Fi SSV6x5x opcional (firmware obtido pelo usuário)
docs/         hardware verificado e devlog
```

Licença GPL-2.0-or-later (ver `LICENSE`); créditos e licenças de
terceiros em `NOTICE`.

---

# Roque Linux (EN)

A minimal Linux distribution for Rockchip RK3229 TV boxes (MXQ and
similar) — the ones left in a drawer after factory software stopped
being supported.

The system boots from a microSD card, runs **entirely in RAM**
(initramfs, zero swap), gives you a root console on HDMI/serial, and
defaults to automatic networking (Ethernet + DHCP). It is a lean
base for trying out scripts, light services and local software on
the TV. Scope today: **RK3229 tested on real hardware only**;
`docs/hardware/` records what was verified and how.

Highlights (validated on hardware): own Linux 7.3.8 kernel (4 CPUs,
cpufreq, custom WFI cpuidle), HDMI 1080p text console, serial
115200, Ethernet DHCP, SSH on port 3229 (key-only), optional in-box
SSV6x5x Wi-Fi (proprietary firmware fetched by you — see
`extras/wifi-ssv6x5x/`), Lima GPU, Hantro/vdec/rga VPU, HDMI/analog/
SPDIF audio, USB, IR receiver, hardware watchdog, thermal sensor,
and working SSH warm reboot (CRU global reset).

Known limitations: text console only (no graphical environment);
in-box Wi-Fi requires the optional firmware extra (Ethernet works
out of the box); boot is from microSD (internal NAND/eMMC installs
are out of scope); Bluetooth unconfirmed; board variants may need
their own DTB.

Build (see pt-BR section above for details and rationale):
`fetch-sources.sh` → `build-kernel.sh` → `build-uboot.sh` →
(optional Wi-Fi extra) → `build-rk322x.sh` → `mk-sd-rk322x.sh`.
Flash the released `roque-linux-0.1.img.xz` with `dd` (verify the
SHA-256 on the release page). License: GPL-2.0-or-later; see
`NOTICE` for third-party credits.
