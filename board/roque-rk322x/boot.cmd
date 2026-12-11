# ROQUE boot script for RK322x (U-Boot script format).
# FALLBACK: so usado se o extlinux/extlinux.conf falhar (U-Boot obedece
# extlinux primeiro). Carrega kernel+dtb+rootfs.cpio.gz via INITRD
# (rootfs inteiro em RAM; SEM root= no ramdisk).
# Console: ttyS2,115200 (RK322x debug UART) + tty1 (HDMI).

setenv bootargs "earlycon=uart8250,mmio32,0x11030000 console=ttyS2,115200n8 console=tty1 consoleblank=0 loglevel=7 ${extraargs}"

load ${devtype} ${devnum} ${kernel_addr_r} boot/zImage
load ${devtype} ${devnum} ${fdt_addr_r} boot/dtb/rk322x-box.dtb
load ${devtype} ${devnum} ${ramdisk_addr_r} boot/rootfs.cpio.gz
fdt addr ${fdt_addr_r}
bootz ${kernel_addr_r} ${ramdisk_addr_r}:${filesize} ${fdt_addr_r}
