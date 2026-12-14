# Roque Linux

Uma distro Linux mínima para TV boxes com SoC Rockchip RK3229 (MXQ e similares) — aquelas esquecidas na gaveta.

A ideia é simples: dar um segundo turno pra esse hardware ~(4CPU/1GB). O sistema boota do SD, roda **inteiro em RAM** (initramfs, sem swap), sobe com root direto no HDMI/serial e deixa a rede no automático (eth com DHCP). É uma base para testar serviços e software local na TV ou headless.

Escopo atual: **só rk3229 testada por enquanto** Outras placas podem funcionar, mas não estão validadas — `docs/hardware/` diz o que foi verificado, como, e o que ainda falta confirmar.

## O que funciona (validado no hardware)

- Kernel próprio Linux 7.3.8 (config em `configs/kernel-rk3229.config`) com 4 CPUs, cpufreq e driver cpuidle próprio (o PSCI de CPU suspend deste firmware não retorna — ver limitações);
- HDMI 1080p com fonte grande no console e serial (115200 na `ttyS2`);
- Rede: Ethernet DHCP automática; SSH na porta 3229 só com chave;;
- Wi-Fi embutido SSV6x5x **como extra opcional** (firmware proprietário obtido por você — ver `extras/wifi-ssv6x5x/`);
- GPU lima, VPU (hantro/vdec/rga), áudio HDMI/analógico/SPDIF, USB, receptor de infravermelho, watchdog, sensor de temperatura;
- Logs de diagnóstico em RAM e na partição LOG do SD (legíveis no PC sem SSH);
- Warm reboot via SSH funcionando (reset global do CRU, não SMC);

## Limitações conhecidas

- Sem ambiente gráfico: console de texto no HDMI/serial;
- O Wi-Fi embutido depende do extra com firmware proprietário (Ethernet funciona sem ele, de primeira);
- Boot é por cartão SD. A flash interna varia conforme a box (NAND e eMMC); se uma ROM quebrada travar antes do SD, o sintoma é tela preta (com/sem cartão);
- Bluetooth: **a confirmar** (nenhum adapter observado na unidade de referência);
- Cada unidade de MXQ pode ter variantes de placa/flash; DTB errado = tela preta. O DTS versionado é o da unidade de referência.;

## Como compilar

Requisitos: host Linux x86_64 com ferramentas usuais (`curl`, `git`, `tar`, `python3`, compiladores). A árvore de build gerada **passa de 10 GB**. Um host ARM com cross-compiler equivalente também serve (`CROSS_COMPILE` ajustável nos scripts).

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

Configuração local opcional em `.env` pra SSID/senha, IP fixo e o caminho da chave SSH. Sem `.env`, sobe só com eth e serial.


# Estrutura

```
configs/      defconfigs (Buildroot/kernel) — o sistema
scripts/      fetch e builds (fontes, kernel, U-Boot, rootfs, imagem SD)
board/        overlay do rootfs, patches, DTS, post-build/post-image
extras/       Wi-Fi SSV6x5x opcional (firmware obtido pelo usuário)
docs/         hardware verificado e devlog
```


Licença GPL-2.0-or-later (ver `LICENSE`); créditos e licenças de terceiros em `NOTICE`.

---


# Roque Linux

A minimal Linux distro for TV boxes with the Rockchip RK3229 SoC (MXQ and similar models) — those forgotten in a drawer.

The idea is simple: give this hardware a second life (~4 CPUs/1 GB). The system boots from SD, runs entirely in RAM (initramfs, no swap), drops into a root console over HDMI/serial, and brings up the network automatically (Ethernet with DHCP). It’s a base for testing services and local software on a TV or headless.

Current scope: **only the RK3229 has been tested so far**. Other boards may work, but they haven’t been validated—`docs/hardware/` documents what has been verified, how it was tested, and what still needs confirmation.

## What works (validated on hardware)

- Custom Linux 7.3.8 kernel (`configs/kernel-rk3229.config`) with 4 CPUs, cpufreq, and a custom cpuidle driver (this firmware’s PSCI CPU suspend does not return—see limitations);
- 1080p HDMI with a large-font console, and serial at 115200 on `ttyS2`;
- Networking: automatic DHCP over Ethernet; SSH on port 3229, key authentication only;
- Built-in SSV6x5x Wi-Fi as an **optional extra** (proprietary firmware obtained by you—see `extras/wifi-ssv6x5x/`);
- Lima GPU, VPU (hantro/vdec/rga), HDMI/analog/SPDIF audio, USB, infrared receiver, watchdog, temperature sensor;
- Diagnostic logs in RAM and on the SD’s LOG partition (readable on a PC without SSH);
- Warm reboot over SSH works (global CRU reset, not SMC);

## Known limitations

- No graphical environment: text console over HDMI/serial;
- Built-in Wi-Fi depends on the extra containing proprietary firmware (Ethernet works out of the box);
- Boots from SD card. Internal flash varies by box (NAND or eMMC); if a broken ROM hangs before booting from SD, the symptom is a black screen (with or without a card);
- Bluetooth: **to be confirmed** (no adapter observed in the reference unit);
- MXQ units may have different board/flash variants; the wrong DTB means a black screen. The version-controlled DTS is for the reference unit.

## How to build

Requirements: an x86_64 Linux host with the usual tools (`curl`, `git`, `tar`, `python3`, compilers). The generated build tree **exceeds 10 GB**. An ARM host with an equivalent cross-compiler also works (`CROSS_COMPILE` can be adjusted in the scripts).

```bash
./scripts/fetch-sources.sh        # Pinned Buildroot, kernel, U-Boot, OP-TEE sources
./scripts/setup-buildroot.sh      # Extracts Buildroot (x86/QEMU)
# Buildroot toolchain (build-rk322x.sh generates buildroot-arm on the first run;
# the toolchain target prepares the cross-compiler for the kernel/U-Boot):
tar xf vendor/buildroot-2024.02.tar.xz && mv buildroot-2024.02 buildroot-arm
ln -sfn ../../configs/roque_rk322x_defconfig buildroot-arm/configs/
ln -sfn ../../board/roque-rk322x buildroot-arm/board/
make -C buildroot-arm roque_rk322x_defconfig
make -C buildroot-arm HOSTCC="gcc -std=gnu17" HOSTCXX="g++ -std=gnu++17" \
     HOST_TAR_CONF_OPTS="--without-selinux --disable-acl" toolchain -j"$(nproc)"
./scripts/build-kernel.sh         # Kernel + DTB + modules -> work/boot, staging
./scripts/build-uboot.sh          # U-Boot + OP-TEE (native TPL) -> work/boot
ROQUE_WIFI_BUILD=1 ./extras/wifi-ssv6x5x/build-wifi.sh   # Optional: built-in Wi-Fi
./scripts/build-rk322x.sh         # Complete root filesystem
./scripts/mk-sd-rk322x.sh         # Generates roque-rk3229.img
```

Optional local configuration in `.env` for the SSID/password, static IP, and SSH key path. Without `.env`, it boots with Ethernet and serial only.

# Structure

```text
configs/      defconfigs (Buildroot/kernel) — the system
scripts/      fetch and build scripts (sources, kernel, U-Boot, root filesystem, SD image)
board/        root filesystem overlay, patches, DTS, post-build/post-image
extras/       Optional SSV6x5x Wi-Fi (firmware obtained by the user)
docs/         verified hardware and devlog
```

GPL-2.0-or-later license (see `LICENSE`); third-party credits and licenses in `NOTICE`.
