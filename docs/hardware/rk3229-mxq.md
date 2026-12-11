# Hardware — RK3229 (unidade de referência)

Somente afirmações verificadas na sessão de desenvolvimento
(outubro–dezembro de 2026), cada uma com a fonte/comando que a
comprova. O que não foi verificado está marcado **a confirmar** —
não preencha buracos com dados de internet.

Unidade de referência: TV-box MXQ "4K" com RK3229, 1 GiB RAM,
flash interna eMMC (SanDisk/Toshiba `Q2J55L` via mmc2). Uma segunda
unidade similar (NAND interna) **não** foi validada com este sistema.

## Ficha verificada

| Bloco | Valor/nome | Como foi verificado |
|---|---|---|
| SoC | Rockchip RK3229, 4× Cortex-A7, NEON/VFPv4 | `/proc/cpuinfo` (`armv7l`, "CPU implementer 0x41…"), `uname -m` |
| CPUs utilizáveis | 4 online | `/sys/devices/system/cpu/online` = `0-3`, `nproc` = 4 |
| cpufreq | 600 MHz–1,2 GHz, governor `ondemand` | `/sys/devices/system/cpu/cpu0/cpufreq/` (`scaling_driver=cpufreq-dt`), DTB OPPs |
| RAM | 1 GiB total (975 MiB úteis c/ CMA no kernel da época; kernel atual: `free` ≈ 1.000.944 kB total) | `free`, `/proc/meminfo` |
| Swap | zero (kernel sem `CONFIG_SWAP`) | `free` (`Swap: 0`), `/proc/swaps` inexistente |
| Boot | microSD via U-Boot/extlinux; p1 BOOT + p2 LOG, PARTUUID fixo | `scripts/mk-sd-rk322x.sh`, boot validado no hardware |
| Flash interna | eMMC nesta unidade (mmc2); outra unidade era NAND | `dmesg` mmc2; **variante por unidade — a confirmar em cada placa** |
| NAND interna | sem suporte mainline do controlador neste kernel | `nand-controller disabled` no DTS (unidade eMMC); unidade NAND não validada |
| Ethernet | GMAC 100 Mbit (PHY integrado, não é gigabit) | `dmesg`, `/sys/class/net/eth0/speed` (sessão out/2026) |
| Wi-Fi embutido | SSV6x5x SDIO `3030:3030`, id ROM SSV6006(C0) | `dmesg` (`ssv6x5x SSV6006`), `lsmod`; exige firmware proprietário (extra opcional) |
| GPU | Mali-450 via driver `lima` | `/dev/dri/renderD128`, `lsmod lima` |
| VPU | hantro-vpu + rockchip-vdec + rga | `/dev/video0`…`/dev/video3`, `lsmod` |
| Áudio | 3 cartões ALSA: HDMI, analog (codec RK3228), SPDIF | `/proc/asound/cards` |
| HDMI | conector `card0-HDMI-A-1`, modos até 1080p, fbcon | `/sys/class/drm/card0-HDMI-A-1/status|modes`, `/dev/fb0` |
| USB | hosts EHCI/OHCI/DWC2 (6 barramentos enumerados) | `lsusb`, `/sys/bus/usb/devices/` |
| IR | receptor `gpio-ir-recv` em GPIO1_11, mapa `rc-x96max`, decoders NEC/SANYO/SHARP/JVC | `/sys/class/rc/rc0/protocols`, DTS (sessão dez/2026) |
| Serial | console `ttyS2` 115200 n8 @ 0x11030000 (+ HDMI tty1) | cmdline de boot, `board_debug_uart_init` do U-Boot |
| LED | LED `working` (GPIO3_21 no DTS), acende com faces do boot | `/sys/class/leds/`, DTS |
| Térmico | zona `cpu-thermal` exposta; 55 °C idle, 78 °C máx em 45 s de carga 4 núcleos @1,2 GHz (registro de sessão, 09/12/2026) | `/sys/class/thermal/thermal_zone*/temp` |
| Watchdog | DW watchdog em `/dev/watchdog` | `ls -l /dev/watchdog`, DTS `watchdog@110a0000` |
| cpuidle | driver próprio `rk322x_wfi` (WFI sem SMC) | `/sys/devices/system/cpu/cpuidle/current_driver` |
| Tensão/tipo da RAM | DDR (tipo e clock exatos por unidade) | **a confirmar** (placa sem datasheet público conferido aqui) |
| Bluetooth | — | **a confirmar**: nenhum adapter observado na unidade de referência |
| GPIO (demais pinos) | — | **a confirmar**: só IR (gpio1_11) e LED estão descritos/validados no DTS |

## Notas de bancada (reproduzíveis)

- Console serial: adaptador CH340 em `ttyS2`, 115200 8N1, sem VCC
  (só TX/RX/GND). No host, o device pode renumerar a cada power-on.
- Boot frio por SD é o caminho confiável; alteração de kernel/DTB
  durante desenvolvimento deve manter backup na partição LOG.
- Warm reboot por SSH: funciona com reset global do CRU
  (handler prio 200) + TPL nativo; o caminho `SYSTEM_RESET` via
  SMC deste firmware não completa o boot a quente (ver devlog 0.1).
- Sem KVM não há emulação RK3229 disponível para validar ARM;
  QEMU x86 aqui só exercita a stack de software (ver `board/roque/`).
