#!/bin/sh
# ROQUE-PURO post-build (bancada QEMU x86): read-only + tmpfs, logs em RAM.
set -e
TARGETDIR="${1:-$TARGET_DIR}"

# fstab: initramfs/rootfs. /var/log ja e symlink p/ /tmp (tmpfs) no
# skeleton Buildroot, entao logs em RAM sem linha extra.
mkdir -p "$TARGETDIR/etc"
cat > "$TARGETDIR/etc/fstab" <<'EOF'
proc /proc proc defaults 0 0
sysfs /sys sysfs defaults 0 0
devpts /dev/pts devpts defaults,gid=5,mode=620 0 0
tmpfs /tmp tmpfs nosuid,nodev,mode=1777 0 0
EOF

# inittab: sem swapon, syslog desligado por padrao.
# ttyS0 (serial/QEMU) e tty1 (VGA): console root direto via login -f root.
mkdir -p "$TARGETDIR/etc"
cat > "$TARGETDIR/etc/inittab" <<'EOF'
::sysinit:/bin/mkdir -p /dev/pts /tmp
::sysinit:/bin/mount -a
::sysinit:/sbin/ifconfig lo up
ttyS0::respawn:/bin/login -f root
tty1::respawn:/bin/login -f root
::shutdown:/bin/umount -a -r
EOF

# motd
echo "ROQUE-PURO qemu - zero swap, read-only, logs em RAM (tmpfs)" > "$TARGETDIR/etc/motd"
