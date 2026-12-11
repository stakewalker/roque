#!/bin/sh
# Roque Linux post-build rk3229: sistema minimo — ROOTFS INTEIRO EM RAM
# (initramfs: buildroot gera rootfs.cpio.gz; kernel proprio com
# BLK_DEV_INITRD/RD_GZIP=y). Sem particao root no SD.
# Console root direto (tty1 HDMI / ttyS2 serial).
set -e
TARGETDIR="${1:-$TARGET_DIR}"
TOP="$(dirname "$0")/../.."

# 1. /boot DENTRO do cpio: zImage+dtb gerados por scripts/build-kernel.sh
#    em work/boot/ (fallback: board/roque-rk322x/ref/boot/ p/ quem ja tem
#    binarios proprios). O post-image.sh extrai este /boot do cpio p/
#    a particao BOOT do SD (fonte unica = cpio).
BOOTDIR="${ROQUE_BOOTDIR:-$TOP/work/boot}"
[ -f "$BOOTDIR/zImage" ] || BOOTDIR="$TOP/board/roque-rk322x/ref/boot"
mkdir -p "$TARGETDIR/boot/dtb" "$TARGETDIR/boot/extlinux"
cp "$BOOTDIR/zImage" "$TARGETDIR/boot/zImage"
cp "$BOOTDIR/rk322x-box.dtb" "$TARGETDIR/boot/dtb/rk322x-box.dtb"
python3 "$TOP/board/roque-rk322x/mkimage-script.py" \
  "$TOP/board/roque-rk322x/boot.cmd" "$TARGETDIR/boot/boot.scr"
# INITRD /boot/rootfs.cpio.gz + SEM root=: o /init fs/cpio/init monta
# devtmpfs e exec /sbin/init (busybox) — root em RAM.
# p1 do SD mantem label-id fixo 52514F45 (scripts/mk-sd-rk322x.sh).
cat > "$TARGETDIR/boot/extlinux/extlinux.conf" <<'EOF'
LABEL Roque
  LINUX /boot/zImage
  FDT /boot/dtb/rk322x-box.dtb
  INITRD /boot/rootfs.cpio.gz
  APPEND earlycon=uart8250,mmio32,0x11030000 console=ttyS2,115200n8 console=tty1 consoleblank=0 loglevel=7 maxcpus=4
LABEL Roque-Rescue
  LINUX /boot/zImage
  FDT /boot/dtb/rk322x-box.dtb
  INITRD /boot/rootfs.cpio.gz
  APPEND earlycon=uart8250,mmio32,0x11030000 console=ttyS2,115200n8 console=tty1 consoleblank=0 loglevel=7 maxcpus=1 nomodeset
LABEL Roque-Verbose
  LINUX /boot/zImage
  FDT /boot/dtb/rk322x-box.dtb
  INITRD /boot/rootfs.cpio.gz
  APPEND earlycon=uart8250,mmio32,0x11030000 console=ttyS2,115200n8 console=tty1 loglevel=7
EOF

# 2. fstab/inittab: SEM particao root (root=nao existe mais); /mnt/log =
#    p2 do SD (label ROQUELOG, ext4 rw) p/ /log-dev.txt (S60diag) e o
#    fluxo "ler plugando o SD". tty1 = console root direto.
# p2 por DEVICE (nao LABEL): o busybox mount NAO resolve label
# (sem FEATURE_MOUNT_LABEL no config — invalidava o mount -a).
# DUAS linhas de p2: /dev/mmcblk0p2 = boot por SD (SD=mmcblk0);
# /dev/mmcblk2p2 = boot por FLASH interno (eMMC=mmcblk2, provado na 5g).
# mount -a segue em frente se uma das duas nao existir (modest, provado).
mkdir -p "$TARGETDIR"/etc "$TARGETDIR"/mnt/log
cat > "$TARGETDIR/etc/fstab" <<'EOF'
proc /proc proc defaults 0 0
sysfs /sys sysfs defaults 0 0
devpts /dev/pts devpts defaults,gid=5,mode=620 0 0
tmpfs /tmp tmpfs nosuid,nodev,mode=1777 0 0
/dev/mmcblk0p2 /mnt/log ext4 defaults 0 2
/dev/mmcblk2p2 /mnt/log ext4 defaults 0 2
EOF
cat > "$TARGETDIR/etc/inittab" <<'EOF'
::sysinit:/bin/mkdir -p /dev/pts /tmp
::sysinit:/bin/mount -a
::sysinit:/sbin/ifconfig lo up
::sysinit:/etc/init.d/rcS
ttyS2::respawn:/sbin/getty -L ttyS2 115200 vt100
tty1::respawn:/bin/login -f root
::shutdown:/bin/umount -a -r
EOF

# 3. Redes/SSH (mesma config de antes; PSK nunca em log/commit).
# /lib/modules e /lib/firmware -> /usr/lib/* (modprobe do busybox e o
# request_firmware do kernel so olham /lib/* — achados no log-dev).
mkdir -p "$TARGETDIR/lib"
ln -sfn ../usr/lib/modules "$TARGETDIR/lib/modules"
ln -sfn ../usr/lib/firmware "$TARGETDIR/lib/firmware"
# Wi-Fi e SSH sao OPCIONAIS no build (padrao da casa: tudo automatico —
# ethernet com DHCP basta p/ a primeira subida). Sem SSID: nenhuma
# config de wifi na imagem. PSK em .env local (nunca commitar), vai
# so p/ wpa_supplicant.conf chmod 600.
ROQUE_WIFI_SSID="${ROQUE_WIFI_SSID:-}"
ROQUE_WIFI_PSK="${ROQUE_WIFI_PSK:-}"
if [ -n "$ROQUE_WIFI_SSID" ]; then
    # PSK/SSID escapados p/ aspas do wpa_supplicant
    ssid_q=$(printf '%s' "$ROQUE_WIFI_SSID" | sed 's/\\/\\\\/g; s/"/\\"/g')
    psk_q=$(printf '%s' "$ROQUE_WIFI_PSK" | sed 's/\\/\\\\/g; s/"/\\"/g')
    cat > "$TARGETDIR/etc/wpa_supplicant.conf" <<WPAEOF
country=BR
ctrl_interface=DIR=/var/run/wpa_supplicant
network={
    ssid="$ssid_q"
    psk="$psk_q"
}
WPAEOF
    chmod 600 "$TARGETDIR/etc/wpa_supplicant.conf"
else
    rm -f "$TARGETDIR/etc/wpa_supplicant.conf"
    echo "aviso: ROQUE_WIFI_SSID vazio — imagem sem Wi-Fi configurado (ethernet DHCP)" >&2
fi

ROQUE_WIFI_MASK="${ROQUE_WIFI_MASK:-255.255.255.0}"
ROQUE_WIFI_GW="${ROQUE_WIFI_GW:-}"
ROQUE_ETH_MASK="${ROQUE_ETH_MASK:-255.255.255.0}"
ROQUE_ETH_GW="${ROQUE_ETH_GW:-}"
# MAC do wlan0 e aleatoria A CADA BOOT — feita no init do driver
# (overlay-modules/usr/lib/firmware/ssv6x5x-wifi.cfg:
#  ignore_efuse_mac=1 + mac_address_mode=1). Trocar MAC depois do init
# (ifconfig hw ether) QUEBRA a associacao neste chip. NAO reintroduzir.
# eth0 = DHCP automatico. wlan0: IP estatico SOMENTE se ROQUE_WIFI_IP
# definido (sair do pool DHCP do roteador); vazio = DHCP tambem.
cat > "$TARGETDIR/etc/network.conf" <<NETEOF
# Rede do Roque Linux (consumida por S40net). NO RAM: alterar exige reflash.
ROQUE_ETH_IP=""                 # ignorado; eth0 usa DHCP automatico
ROQUE_ETH_MASK="$ROQUE_ETH_MASK"
ROQUE_ETH_GW="$ROQUE_ETH_GW"    # fallback; DHCP fornece gateway quando disponivel
ROQUE_WIFI_SSID="$ROQUE_WIFI_SSID"
ROQUE_WIFI_IP="${ROQUE_WIFI_IP:-}"
ROQUE_WIFI_MASK="$ROQUE_WIFI_MASK"
ROQUE_WIFI_GW="$ROQUE_WIFI_GW"
NETEOF
chmod 644 "$TARGETDIR/etc/network.conf"

# gerenciamento de rede e nosso (S40net); init scripts genericos do buildroot fora
rm -f "$TARGETDIR/etc/init.d/S50wpa_supplicant"
rm -f "$TARGETDIR/etc/init.d/S40network"

# authorized_keys de root (a unica forma de SSH; root sem senha de
# login local). ROQUE_SSH_KEY opcional: sem chave, SSH fica sem acesso
# (login so no console HDMI/serial) — gere uma com ssh-keygen e ponha
# o caminho no .env se quiser SSH.
if [ -n "${ROQUE_SSH_KEY:-}" ]; then
    [ -s "$ROQUE_SSH_KEY" ] || { echo "ERRO: ROQUE_SSH_KEY nao existe/vazio: $ROQUE_SSH_KEY" >&2; exit 1; }
    mkdir -p "$TARGETDIR/root/.ssh"
    cat "$ROQUE_SSH_KEY" > "$TARGETDIR/root/.ssh/authorized_keys"
    chmod 700 "$TARGETDIR/root/.ssh"
    chmod 600 "$TARGETDIR/root/.ssh/authorized_keys"
else
    rm -f "$TARGETDIR/root/.ssh/authorized_keys"
    echo "aviso: ROQUE_SSH_KEY vazio — SSH sem chave (so console local)" >&2
fi

# 4. dropbear: pega /etc/default/dropbear do OVERLAY (-s -g -p 3229).
# Chave de host regenera a cada boot (RAM) — troca o known_hosts;
# persistencia futura, ver AGENTS.md 7b (p2 LOG).
# 5. motd: art "ROQUE" (figlet) AMARELO bold (ANSI 1;33) + info em branco.
#    Art EXATO escolhido pelo usuario (2 linhas finais = 7x art + "MMb ;").
{
  printf '\033[1;33m'
  cat <<'ROQUE_ART'
`7MM"""Mq.   .g8""8q.     .g8""8q. `7MMF'   `7MF'`7MM"""YMM
  MM   `MM..dP'    `YM. .dP'    `YM. MM       M    MM    `7
  MM   ,M9 dM'      `MM dM'      `MM MM       M    MM   d
  MMmmdM9  MM        MM MM        MM MM       M    MMmmMM
  MM  YM.  MM.      ,MP MM.      ,MP MM       M    MM   Y  ,
  MM   `Mb.`Mb.    ,dP' `Mb.    ,dP' YM.     ,M    MM     ,M
.JMML. .JMM. `"bmmd"'     `"bmmd"'    `bmmmmd"'  .JMMmmmmMMM
                              MMb ;
ROQUE_ART
  printf '\033[0m'
  echo "ROQUE-PURO rk322x - zero swap, rootfs em RAM (initramfs)"
  echo "ssh: porta 3229 (NAO e 22) | /log-dev.txt na particao LOG do SD"
  echo "eth0: DHCP automatico (metrica 100)"
  if [ -n "${ROQUE_WIFI_IP:-}" ]; then echo "wlan0: $ROQUE_WIFI_IP (ssh root na rede wifi)"; fi
} > "$TARGETDIR/etc/motd"
