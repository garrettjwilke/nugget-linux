#!/bin/bash
# Usage (in container): kbuild.sh [make targets...]   CROSS defaults to Debian's m68k-linux-gnu-
set -e
cd /src/linux
CROSS=${CROSS:-m68k-linux-gnu-}
# NET=1: the networking build, in its own tree (macplus_net.config fragment);
# DOOM=1: DOOM's (macplus_doom.config: no console, printk, floppy or mouse);
# HDROOT=1 (with NET=1): the hard disk's (macplus_hdroot.config too: its
# root read from the disk, not kept in RAM)
if [ -n "$NET" ] && [ -n "$HDROOT" ]; then V=-nethd; F="macplus_net.config macplus_hdroot.config"
elif [ -n "$NET" ]; then V=-net; F=macplus_net.config
elif [ -n "$DOOM" ]; then V=-doom; F=macplus_doom.config
else V=; F=; fi
if [ -n "$RADIUS" ]; then V="${V}-radius"; F="${F:+$F }macplus_radius.config"; fi
D=macplus_defconfig
# LISA=1: the Lisa's kernel, in its own tree
if [ -n "$LISA" ]; then V=-lisa; F=; D=lisa_defconfig; fi
O=/home/build/work/kbuild$V
mkdir -p $O
CONFIGS="$D${F:+ $F}"
regen=; [ -f $O/.config ] || regen=1
for c in $CONFIGS; do [ arch/m68k/configs/$c -nt $O/.config ] && regen=1; done
if [ -n "$regen" ]; then
  make O=$O ARCH=m68k CROSS_COMPILE=$CROSS $CONFIGS >/dev/null
fi
# keep an existing .config in step with defconfig changes that matter
if ! grep -q "^CONFIG_KERNELBASE=0x1000$" $O/.config; then
  scripts/config --file $O/.config --set-val KERNELBASE 0x1000
  make O=$O ARCH=m68k CROSS_COMPILE=$CROSS olddefconfig >/dev/null
fi
# LISA_SERCON=1 (the Lisa): its kernel messages on Serial B too (console=ttyS1,
# for testing in a MAME with serial ports: lisa/NOTES.md); else as defconfig has it
if [ -n "$LISA" ]; then
  want=$(sed -n 's/^CONFIG_BOOTPARAM_STRING="\(.*\)"$/\1/p' arch/m68k/configs/lisa_defconfig)
  [ -n "$LISA_SERCON" ] && want="console=ttyS1 $want"
  if ! grep -qF "CONFIG_BOOTPARAM_STRING=\"$want\"" $O/.config; then
    scripts/config --file $O/.config --set-str BOOTPARAM_STRING "$want"
    make O=$O ARCH=m68k CROSS_COMPILE=$CROSS olddefconfig >/dev/null
  fi
fi
# The Lisa: no printk (~90 KB of the kernel's RAM: its code, its buffers and
# every message's text); a LISA_SERCON=1 build (debugging) or a
# LISA_VERBOSE=1 one (the messages on the screen at boot, and dmesg) has it back
if [ -n "$LISA" ]; then
  want=$([ -n "$LISA_SERCON$LISA_VERBOSE" ] && echo y || echo n)
  have=$(grep -q "^CONFIG_PRINTK=y" $O/.config && echo y || echo n)
  if [ $have != $want ]; then
    scripts/config --file $O/.config $([ $want = y ] && echo --enable || echo --disable) PRINTK
    # (its log 4 KB, as lisa_defconfig: off, the setting went, and back on
    # it's the default 128 KB)
    [ $want = y ] && scripts/config --file $O/.config --set-val LOG_BUF_SHIFT 12
    make O=$O ARCH=m68k CROSS_COMPILE=$CROSS olddefconfig >/dev/null
  fi
fi
# Unified lean default + DEBUG=1 opt-in for all HD / Radius builds:
# By default, HDROOT and Radius builds strip PRINTK + SCC serial to save ~130 KB RAM.
# Set DEBUG=1 (or legacy RADIUS_VERBOSE=1) to re-enable printk, bootlog, and SCC serial console.
if [ -n "$HDROOT$RADIUS" ] && [ -z "$LISA" ] && [ -z "$DOOM" ]; then
  want=$([ -n "$DEBUG$RADIUS_VERBOSE" ] && echo y || echo n)
  have_p=$(grep -q "^CONFIG_PRINTK=y" $O/.config && echo y || echo n)
  have_s=$(grep -q "^CONFIG_SERIAL_MACPLUS_SCC=y" $O/.config && echo y || echo n)
  if [ "$want" = y ]; then
    want_cmd="console=ttyS0 console=tty0 root=mtd0 rootfstype=romfs fbcon=margin:1 slub_max_order=0"
  else
    want_cmd="console=tty0 root=mtd0 rootfstype=romfs fbcon=margin:1 slub_max_order=0"
  fi
  if [ "$have_p" != "$want" ] || [ "$have_s" != "$want" ] || ! grep -qF "CONFIG_BOOTPARAM_STRING=\"$want_cmd\"" $O/.config; then
    flag=$([ "$want" = y ] && echo --enable || echo --disable)
    scripts/config --file $O/.config $flag PRINTK $flag MACPLUS_BOOTLOG \
      $flag SERIAL_CORE $flag SERIAL_CORE_CONSOLE \
      $flag SERIAL_MACPLUS_SCC $flag SERIAL_MACPLUS_SCC_CONSOLE
    if [ "$want" = y ]; then
      scripts/config --file $O/.config --set-val LOG_BUF_SHIFT 12
    fi
    scripts/config --file $O/.config --set-str BOOTPARAM_STRING "$want_cmd"
    make O=$O ARCH=m68k CROSS_COMPILE=$CROSS olddefconfig >/dev/null
  fi
# The Plus floppy shows the kernel's messages at boot; MACPLUS_QUIET=1: the Lisa's
# status lines instead (either way they're in dmesg); DOOM's has no printk
elif [ -z "$LISA" ] && [ -z "$DOOM" ]; then
  want=$([ -n "$MACPLUS_QUIET" ] && echo n || echo y)
  if ! grep -q "^CONFIG_MACPLUS_BOOTLOG=$want" $O/.config; then
    scripts/config --file $O/.config $([ $want = y ] && echo --enable || echo --disable) MACPLUS_BOOTLOG
    make O=$O ARCH=m68k CROSS_COMPILE=$CROSS olddefconfig >/dev/null
  fi
fi
# PROF=1: the sampling profiler (/proc/pcprof), for measuring only
want=$([ -n "$PROF" ] && echo y || echo n)
if ! grep -q "^CONFIG_MACPLUS_PROF=$want" $O/.config && { [ $want = y ] || grep -q "^CONFIG_MACPLUS_PROF=y" $O/.config; }; then
  scripts/config --file $O/.config $([ $want = y ] && echo --enable || echo --disable) MACPLUS_PROF
  make O=$O ARCH=m68k CROSS_COMPILE=$CROSS olddefconfig >/dev/null
fi
make O=$O ARCH=m68k CROSS_COMPILE=$CROSS -j$(nproc) "$@"
