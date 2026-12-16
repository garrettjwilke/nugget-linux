#!/bin/bash
# Runs in the macplus-build container: builds boot.bin and stage2.bin, and
# from each kernel + ROMfs image given (NAME=FILE, made by mkimage.sh) a
# compressed stream build/stream-NAME.bin for mkfloppy.py: the kernel's
# gzip stream, the ROMfs's, then their total size (4 bytes, big endian).
# The kernel is the same in every image, so it's compressed once and every
# stream starts with the same bytes (what lets them share a disk 1).
set -e
cd /floppy
P=m68k-macplus-uclinux-uclibc-
K=/src/linux
KO=/home/build/work/kbuild${NET:+-net}${RADIUS:+-radius}
[ $# -eq 0 ] && [ -n "$HDROOT" ] && KO=/home/build/work/kbuild${NET:+-net}hd${RADIUS:+-radius}
[ -d "$KO" ] || KO=/home/build/work/kbuild${NET:+-net}${HDROOT:+hd}${RADIUS:+-radius}
B=/floppy/build
mkdir -p /tmp/fl $B
rm -f $B/stream-*.bin

${P}gcc -m68000 -c -o /tmp/fl/boot.o boot.S
${P}ld -Ttext=0 --oformat binary -o boot.bin /tmp/fl/boot.o
echo "boot.bin: $(stat -c %s boot.bin) bytes (max $((1024 - 0x8A)))"
# scsidrvr.bin: the SCSI disk image's Mac OS driver (mkhda.py)
${P}gcc -m68000 -c -o /tmp/fl/scsidrvr.o scsidrvr.S
${P}ld -Ttext=0 --oformat binary -o $B/scsidrvr.bin /tmp/fl/scsidrvr.o

${P}gcc -m68000 -mno-sep-data -std=gnu11 -Os -ffreestanding -fno-builtin -nostdlib -fno-pic \
  -mstrict-align -fno-store-merging -fno-asynchronous-unwind-tables ${RADIUS:+-DRADIUS16} \
  -D__KERNEL__ -I$K/include -I$K/arch/m68k/include -I$KO/include -I$KO/arch/m68k/include/generated \
  -I$K/include/uapi -I$K/arch/m68k/include/uapi -I$KO/arch/m68k/include/generated/uapi \
  -include $K/include/linux/compiler-version.h -include $K/include/linux/kconfig.h \
  -c -o /tmp/fl/stage2.o stage2.c
${P}ld -T stage2.ld -o /tmp/fl/stage2.elf /tmp/fl/stage2.o $(${P}gcc -print-libgcc-file-name)
${P}objcopy -O binary /tmp/fl/stage2.elf $B/stage2.bin
s2=$(stat -c %s $B/stage2.bin)
end=$(${P}nm /tmp/fl/stage2.elf | awk '/ _end$/{print $1}')
echo "stage2: $s2 bytes, ends at 0x$end (limit 0x3C4000)"
[ $((0x$end)) -le $((0x3C4000)) ] || { echo "stage 2 too big"; exit 1; }

# (KERNEL=NAME=FILE: also a kernel alone, its own -- the hard disk's, its
# root left on the disk (HDROOT=1, docker/kbuild.sh) -- to build/stream-NAME.bin)
# zopfli writes standard gzip, just smaller than gzip -9
gz() { zopfli --gzip -i${ZOPFLI_ITER:-15} -c "$1"; }
be32() { printf "$(printf '\\%03o' $(($1 >> 24 & 255)) $(($1 >> 16 & 255)) $(($1 >> 8 & 255)) $(($1 & 255)))"; }
if [ $# -gt 0 ]; then
  klen=$(( 0x$(${P}nm $KO/vmlinux | awk '/ __bss_start$/{print $1}') - 0x1000 ))
  first=
  for spec in "$@"; do
    name=${spec%%=*}; img=${spec#*=}
    head -c $klen $img > /tmp/fl/kernel.bin
    if [ -z "$first" ]; then
      first=$img
      cp /tmp/fl/kernel.bin /tmp/fl/kernel.first
      gz /tmp/fl/kernel.bin > /tmp/fl/kernel.gz
    else
      cmp -s /tmp/fl/kernel.bin /tmp/fl/kernel.first || { echo "$img: not the same kernel as $first"; exit 1; }
    fi
    tail -c +$((klen + 1)) $img > /tmp/fl/romfs.bin
    gz /tmp/fl/romfs.bin > /tmp/fl/romfs.gz
    { cat /tmp/fl/kernel.gz /tmp/fl/romfs.gz
      be32 $(stat -c %s $img); } > $B/stream-$name.bin
    echo "image $name: kernel $klen -> $(stat -c %s /tmp/fl/kernel.gz), romfs $(stat -c %s /tmp/fl/romfs.bin) -> $(stat -c %s /tmp/fl/romfs.gz) bytes"
  done
fi
if [ -n "$KERNEL" ]; then
  name=${KERNEL%%=*}; img=${KERNEL#*=}
  gz $img > /tmp/fl/k.gz
  { cat /tmp/fl/k.gz; be32 $(stat -c %s $img); } > $B/stream-$name.bin
  echo "image $name: kernel alone $(stat -c %s $img) -> $(stat -c %s /tmp/fl/k.gz) bytes"
fi
