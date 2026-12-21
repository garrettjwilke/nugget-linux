#!/bin/bash
# Runs in the macplus-build container. Builds a bFLT BusyBox and stages the
# ROMfs root in ~/work/rootfs (NET=1: ~/work/rootfs-net, with the network
# applets and files, and ~/work/rootfs-desktop: that plus the desktop).
set -e
BB_VER=1.36.1
CROSS=m68k-macplus-uclinux-uclibc-
U=/userland
W=/home/build/work
SFX=${NET:+-net}${RADIUS:+-radius}
SYSROOT=$W/sysroot-bb${RADIUS:+-radius}
CPU_CFLAGS=${RADIUS:+-m68020 -msoft-float}
CPU_CFLAGS=${CPU_CFLAGS:--m68000}
OPT_CFLAGS=${RADIUS:+-O2}
OPT_CFLAGS=${OPT_CFLAGS:--Os}
FRAGS="$U/busybox-nommu-base.config $U/macplus.frag"
if [ -n "$NET" ]; then FRAGS="$FRAGS $U/macplus-net.frag"; else FRAGS="$FRAGS $U/macplus-single.frag"; fi
if [ -n "$RADIUS" ]; then FRAGS="$FRAGS $U/macplus-radius.frag"; fi
mkdir -p ~/src
[ -f ~/src/busybox-$BB_VER.tar.bz2 ] || wget -q -O ~/src/busybox-$BB_VER.tar.bz2 https://busybox.net/downloads/busybox-$BB_VER.tar.bz2
rm -rf $W/busybox$SFX && mkdir -p $W/busybox$SFX && cd $W/busybox$SFX
tar xf ~/src/busybox-$BB_VER.tar.bz2 && cd busybox-$BB_VER
# ls: no lstat a name when listing names (the type from readdir does), and
# its colors without printf -- most of the wait before ls printed (see it)
patch -s -p1 < $U/busybox-ls.patch
# mount: its NFS fallback's host lookup (no NFS in our kernels) brought in
# the resolver -- 8 KB, the single disk's last room (see the patch)
patch -s -p1 < $U/busybox-mount-nonfs.patch
/src/linux/scripts/kconfig/merge_config.sh -m -Q -O . $FRAGS >/dev/null
if [ -n "$RADIUS" ]; then
  sed -i 's/^CONFIG_EXTRA_CFLAGS=.*/CONFIG_EXTRA_CFLAGS="-msep-data -fno-common -m68020 -msoft-float"/' .config
  sed -i 's/^CONFIG_EXTRA_LDFLAGS="\(.*\)"/CONFIG_EXTRA_LDFLAGS="\1 -Wl,-u,__mulsi3,-u,__divsi3,-u,__udivsi3,-u,__modsi3,-u,__umodsi3"/' .config
fi
yes "" | make ARCH=m68k CROSS_COMPILE=$CROSS oldconfig >/dev/null
make ARCH=m68k CROSS_COMPILE=$CROSS -j$(nproc) busybox_unstripped busybox.links 2>&1 | grep -E "error|Error" || true
file busybox_unstripped | grep -q BFLT || { file busybox_unstripped; echo "not bFLT"; exit 1; }
ls -l busybox_unstripped
# Each process gets one contiguous power-of-two block for data + bss +
# stack (+ its arguments). Under 32 KB, starting a program needs only a free
# 32 KB block, which matters once 4 MB of RAM is fragmented.
FLTHDR=$(ls /home/build/x-tools/*/bin/*flthdr | head -1)
$FLTHDR -s 10240 busybox_unstripped >/dev/null
per=$($FLTHDR busybox_unstripped | awk '/Data Start/{ds=strtonum($3)} /BSS End/{be=strtonum($3)} /Stack Size/{st=strtonum($3)} END{print be-ds+st}')
echo "busybox per-process RAM: $per bytes (data + bss + stack)"
[ "$per" -le 31744 ] || echo "WARNING: busybox needs a 64 KB block per process now ($per bytes)"

R=$W/rootfs$SFX
rm -rf $R && mkdir -p $R/{bin,sbin,etc,proc,dev,root,tmp,mnt}
if [ -n "$RADIUS" ] || [ -n "$HDROOT" ]; then
  # Static /dev nodes in ROMfs (genromfs @name,c,major,minor) so devtmpfs
  # and its kdevtmpfs kernel thread can be disabled (~25-35 KB RAM saved).
  mkdir -p $R/dev/input
  for d in \
    null,c,1,3 zero,c,1,5 urandom,c,1,9 \
    tty,c,5,0 console,c,5,1 \
    tty0,c,4,0 tty1,c,4,1 tty2,c,4,2 \
    ttyS0,c,4,64 ttyS1,c,4,65 \
    ptyp0,c,2,0 ptyp1,c,2,1 ptyp2,c,2,2 ptyp3,c,2,3 \
    ttyp0,c,3,0 ttyp1,c,3,1 ttyp2,c,3,2 ttyp3,c,3,3 \
    fb0,c,29,0 \
    hd0,c,10,246 fd0,c,10,247 fd1,c,10,248 sound,c,10,249 kcursor,c,10,250; do
    : > "$R/dev/@$d"
  done
  : > "$R/dev/input/@mice,c,13,63"
  : > "$R/dev/input/@event0,c,13,64"
fi
cp busybox_unstripped $R/bin/busybox
while read -r p; do
  case "$p" in ""|/bin/busybox) continue;; esac
  mkdir -p "$R${p%/*}"; ln -sf /bin/busybox "$R$p"
done < busybox.links
# init: nuginit (nuginit.c: a few KB, where BusyBox's init held ~28 KB for
# good), which mounts /proc and /tmp, runs /etc/rc, and keeps a shell on
# tty1 and askfirst on the modem port
rm -f $R/sbin/init $R/linuxrc
${CROSS}gcc --sysroot=$SYSROOT -Os $CPU_CFLAGS -msep-data -fno-common \
  -ffunction-sections -fdata-sections -Wl,--gc-sections -Wl,-elf2flt -Wl,-move-rodata \
  -Wl,-u,__mulsi3,-u,__divsi3,-u,__udivsi3,-u,__modsi3,-u,__umodsi3 -o $R/sbin/init $U/nuginit.c
rm -f $R/sbin/init.gdb
$FLTHDR -s 2048 $R/sbin/init >/dev/null
# fetch: C (it was a shell script: 17 s in MAME; see fetch.c), built as BusyBox
# (libgcc's divide and multiply call each other with 16-bit branches: all
# in at once, as in desktop/Makefile.nugget), with BusyBox's small C library
# (the toolchain's own has threads: 55 KB, against 5.5)
${CROSS}gcc --sysroot=$SYSROOT -Os $CPU_CFLAGS -msep-data -fno-common \
  -ffunction-sections -fdata-sections -Wl,--gc-sections -Wl,-elf2flt -Wl,-move-rodata \
  -Wl,-u,__mulsi3,-u,__divsi3,-u,__udivsi3,-u,__modsi3,-u,__umodsi3 -o $R/bin/fetch $U/fetch.c
rm -f $R/bin/fetch.gdb
$FLTHDR -s 4096 $R/bin/fetch >/dev/null	# (2 KB of buffers on it)
# sntp: the time from a time server, for the desktop's Settings (sntp.c):
# the network set's only
if [ -n "$NET" ]; then
  ${CROSS}gcc --sysroot=$SYSROOT -Os $CPU_CFLAGS -msep-data -fno-common \
    -ffunction-sections -fdata-sections -Wl,--gc-sections -Wl,-elf2flt -Wl,-move-rodata \
    -Wl,-u,__mulsi3,-u,__divsi3,-u,__udivsi3,-u,__modsi3,-u,__umodsi3 -o $R/bin/sntp $U/sntp.c
  rm -f $R/bin/sntp.gdb
  $FLTHDR -s 4096 $R/bin/sntp >/dev/null
fi
if [ -n "$RADIUS" ]; then
  ${CROSS}gcc --sysroot=$SYSROOT -O2 -m68020 -m68881 -msep-data -fno-common \
    -ffunction-sections -fdata-sections -Wl,--gc-sections -Wl,-elf2flt -Wl,-move-rodata \
    -o $R/bin/fputest $U/fputest.c
  rm -f $R/bin/fputest.gdb
  $FLTHDR -s 4096 $R/bin/fputest >/dev/null
fi
if [ -z "$RADIUS" ] && [ -z "$HDROOT" ]; then
  install -m 755 $U/nuggetinstall $R/bin/nuggetinstall
fi
# askfirst: the modem port's shell only on Enter (included on floppies or DEBUG=1;
# skipped on lean HD/Radius builds to save ~24 KB RAM)
if [ -n "$DEBUG$RADIUS_VERBOSE" ] || { [ -z "$RADIUS" ] && [ -z "$HDROOT" ]; }; then
  ${CROSS}gcc --sysroot=$SYSROOT -Os $CPU_CFLAGS -msep-data -fno-common \
    -ffunction-sections -fdata-sections -Wl,--gc-sections -Wl,-elf2flt -Wl,-move-rodata \
    -o $R/bin/askfirst $U/askfirst.c
  rm -f $R/bin/askfirst.gdb
  $FLTHDR -s 1024 $R/bin/askfirst >/dev/null
fi
# fdcopy: nuggetinstall's one-drive copy (see fdcopy.c), skip when no floppies
if [ -z "$RADIUS" ] && [ -z "$HDROOT" ]; then
  ${CROSS}gcc --sysroot=$SYSROOT -Os $CPU_CFLAGS -msep-data -fno-common \
    -ffunction-sections -fdata-sections -Wl,--gc-sections -Wl,-elf2flt -Wl,-move-rodata \
    -o $R/bin/fdcopy $U/fdcopy.c
  rm -f $R/bin/fdcopy.gdb
  $FLTHDR -s 2048 $R/bin/fdcopy >/dev/null
fi
# evtest: what the mouse/keyboard report (no C library, so about 1 KB)
${CROSS}gcc -Os $CPU_CFLAGS -fno-pic -mno-sep-data -ffreestanding -fno-builtin -nostdlib -Wl,-elf2flt -o $R/bin/evtest $U/evtest.c -lgcc
rm -f $R/bin/evtest.gdb
$FLTHDR -s 2048 $R/bin/evtest >/dev/null
# nugdesk (nugdesk.c, -DMACPLUS): the desktop in one program that draws
# straight to the screen: Chicago from the ROM, X's 6x13 for the terminal
# (Microwindows'), the apps' icons and the About logo from desktop/, the
# pointer the kernel's. On the single disk and the set, as on the Lisa.
# "desktop" is its other name; /apps, its built-in apps.
build_nugdesk() {
  /userland/nugdesk-fonts.sh /tmp
  ${CROSS}gcc --sysroot=$SYSROOT -DMACPLUS $3 $NUGDESK_CFLAGS -I/tmp -I/desktop -I/src/linux/arch/m68k/include \
    -Os $CPU_CFLAGS -msep-data -fno-common \
    -ffunction-sections -fdata-sections -Wl,--gc-sections -Wl,-elf2flt -Wl,-move-rodata \
    -Wl,-u,__mulsi3,-u,__divsi3,-u,__udivsi3,-u,__modsi3,-u,__umodsi3 -o $1/bin/nugdesk $U/nugdesk.c \
    $U/str68000.S $U/draw68000.S	# (memcpy... and its fills' and text's rows by hand)
  mkdir -p /floppy/build && mv -f $1/bin/nugdesk.gdb /floppy/build/nugdesk.gdb	# (its symbols: for profiling)
  $FLTHDR -s 7552 $1/bin/nugdesk >/dev/null
  per=$($FLTHDR $1/bin/nugdesk | awk '/Data Start/{ds=strtonum($3)} /BSS End/{be=strtonum($3)} /Stack Size/{st=strtonum($3)} END{print be-ds+st}')
  [ "$per" -le 31744 ] || echo "WARNING: nugdesk needs a 64 KB block per process now ($per bytes): a shell may not start beside it" >&2
  ln -sf nugdesk $1/bin/desktop
  rm -rf $1/apps && mkdir -p $1/apps
  for a in $2; do ln -sf /bin/nugdesk "$1/apps/$a"; done
}
if [ -z "$NET" ]; then build_nugdesk $R "NugMon NuggetInstall NugTerm" -DSINGLE; fi
# TOOLS=1: test programs from userland/tools too (not for the real disks)
if [ -n "$TOOLS" ]; then
  for t in $U/tools/*.c; do
    # (the thread-free uClibc, as BusyBox: the default one's stdio and
    # threads made a tool need a 64 KB block to start)
    ${CROSS}gcc --sysroot=/home/build/work/sysroot-bb -Os -m68000 -msep-data -fno-common -Wl,-elf2flt -Wl,-move-rodata -Wl,-u,__mulsi3,-u,__divsi3,-u,__udivsi3,-u,__modsi3,-u,__umodsi3 -o $R/bin/$(basename $t .c) $t
    rm -f $R/bin/$(basename $t .c).gdb	# elf2flt's debug copy
    $FLTHDR -s 16384 $R/bin/$(basename $t .c) >/dev/null	# stdio needs more than 4 KB
  done
fi
if [ -n "$NET" ]; then
  install -m 755 $U/net-up $R/bin/net-up
  install -m 755 $U/eth-up $R/bin/eth-up
  # (the root is read-only: net-up and eth-up write the name server here)
  ln -sf /tmp/resolv.conf $R/etc/resolv.conf
  printf '127.0.0.1\tlocalhost\n10.0.2.15\tmacplus\n' > $R/etc/hosts
  mkdir -p $R/www/cgi-bin
  install -m 644 $U/www/index.html $R/www/index.html
  install -m 755 $U/www/fetch.cgi $R/www/cgi-bin/fetch
fi
# Pin Home to SCSI ID 1, Apps to SCSI ID 2 and the NugWiki corpus to SCSI ID 3
# so they are not grabbed by auto-probe. The corpus mount is read-only.
# Mount Home first: its Settings checkbox (autoboot) can then skip the
# banner, meminfo and all the other TTY output and go straight to NugDesk.
if [ -n "$NET" ]; then
  cat > $R/etc/rc <<'RC'
home_mounted=
apps_mounted=
mount -t macfat scsi1 /root 2>/dev/null && home_mounted=1
RC
  if [ -n "$RADIUS" ] || [ -n "$HDROOT" ]; then
    cat >> $R/etc/rc <<'RC'
mount -t macfat scsi2 /apps 2>/dev/null && apps_mounted=1
mkdir -p /root/nugwiki
mount -t macfat -o ro scsi3 /root/nugwiki 2>/dev/null
RC
  fi
  cat >> $R/etc/rc <<'RC'
[ -f /root/.config/nugdesk/autoboot ] && exit 0
RC
fi
if [ -n "$RADIUS" ]; then
  # Clear the console on TTY startup without the ASCII art banner
  cat >> $R/etc/rc <<'RC'
printf '\033[H\033[2J'
sed -n 1,3p /proc/meminfo
RC
else
  # /etc/banner: clear the console, then the Nugget Linux banner (asciilogo.txt
  # in the project root, which the build mounts at /out) and a blank line.
  { printf '\033[H\033[2J'; awk '{ sub(/[ \t]+$/, ""); print }' /out/asciilogo.txt; echo; } > $R/etc/banner
  cat >> $R/etc/rc <<'RC'
cat /etc/banner
sed -n 1,3p /proc/meminfo
RC
fi
echo "echo 'Nugget Linux 68K. Command = Ctrl, Option = Alt, Command-\` = Esc.'" >> $R/etc/rc
[ -z "$NET" ] && echo "echo 'nugdesk: the desktop (Option-N a terminal, Option-Q quits).'" >> $R/etc/rc
if [ -n "$NET" ]; then
  cat >> $R/etc/rc <<'RC'
[ -n "$home_mounted" ] && echo 'FAT SCSI disk mounted on /root.'
RC
  if [ -n "$RADIUS" ] || [ -n "$HDROOT" ]; then
    cat >> $R/etc/rc <<'RC'
[ -n "$apps_mounted" ] && echo 'Apps SCSI disk mounted on /apps.'
RC
  fi
fi
cat > $R/etc/profile <<'PRO'
export HOME=/root
export PATH=/bin:/sbin:/usr/bin
export PS1='macplus:\w# '
export HISTFILE=/root/.hush_history
[ "$PWD" = "/" ] && cd "$HOME"
[ -r /root/profile ] && . /root/profile
if [ -x /bin/nugdesk ] && [ -f /root/.config/nugdesk/autoboot ] &&
   [ /proc/self/fd/0 -ef /dev/tty1 ] && [ ! -e /tmp/.autoboot ]; then
	: > /tmp/.autoboot
	exec /bin/nugdesk
fi
PRO
echo "rootfs: $(du -sk $R | cut -f1) KB, $(wc -l < busybox.links) applets"
# The networking set's disk 2: the root above (rootfs-net: no longer a
# disk of its own) plus Nano-X (desktop/build-desktop.sh), as rootfs-desktop.
# /etc/disk2 says which kind booted.
if [ -n "$NET" ]; then
  if [ -z "$RADIUS" ] && [ -z "$HDROOT" ]; then
    /hfs/build-hfs.sh $R		# Mac (HFS) disks: hmount, hls, hcopy ...
  fi
  echo net > $R/etc/disk2
  D=$W/rootfs-desktop${RADIUS:+-radius}
  rm -rf $D && cp -a $R $D
  # nugdesk, the Lisa's desktop too (Nano-X's no longer: 2026-12-04): it
  # keeps the command-line HFS tools (Floppy Saver is floppysaver's work).
  # The apps and games (the SDK's) are on a floppy of their own, as the
  # Lisa's are on its ProFile (make-floppy.sh: nugget-68k-apps.dsk)
  echo desktop > $D/etc/disk2
  echo "echo 'nugdesk: the desktop (Option-N a terminal, Option-Q quits).'" >> $D/etc/rc
  if [ -n "$RADIUS" ] || [ -n "$HDROOT" ]; then
    build_nugdesk $D "NugEdit NugMon NugTerm" -DNO_HFS
    if [ -d /floppy/build/wallpapers ]; then
      mkdir -p $D/wallpapers
      cp -f /floppy/build/wallpapers/* $D/wallpapers/ 2>/dev/null || true
    fi
  else
    build_nugdesk $D "FloppySaver NugEdit NugMon NuggetInstall NugTerm"
  fi
  echo "rootfs-desktop: $(du -sk $D | cut -f1) KB"
fi
