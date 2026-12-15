#!/bin/bash
# Usage (in container): mkimage.sh ROOTFS_DIR OUT_IMAGE
# Builds a ROMfs from ROOTFS_DIR and appends it at __bss_start, which is
# where the 68000 head.S (CONFIG_MTD_UCLINUX) expects to find it.
set -e
ROOT=$1; OUT=$2
CROSS=${CROSS:-m68k-linux-gnu-}
K=/home/build/work/kbuild${NET:+-net}${RADIUS:+-radius}
[ -n "$DOOM" ] && K=/home/build/work/kbuild-doom
[ -n "$LISA" ] && K=/home/build/work/kbuild-lisa
genromfs -f /tmp/rom.bin -d "$ROOT" -V macplus
bss=0x$(${CROSS}nm $K/vmlinux | awk '/ __bss_start$/{print $1}')
${CROSS}objcopy -O binary --pad-to=$bss $K/vmlinux "$OUT"
cat /tmp/rom.bin >> "$OUT"
printf 'kernel+romfs: %d bytes (romfs %d), loads at 0x1000, ends at 0x%x\n' \
  $(stat -c %s "$OUT") $(stat -c %s /tmp/rom.bin) $((0x1000 + $(stat -c %s "$OUT")))
