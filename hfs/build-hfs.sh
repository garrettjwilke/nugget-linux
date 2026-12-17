#!/bin/bash
# Runs in the macplus-build container (from build-userland.sh, for the
# set): builds hfsutils (hfs/hfsutils-3.2.6, the command-line tools for
# Macintosh HFS disks: hmount, hls, hcopy, hformat ...) as one bFLT program,
# hfsutil, and installs it with its links into the root given.
set -e
R=$1
CROSS=${CROSS:-m68k-macplus-uclinux-uclibc-}
W=/home/build/work
FLTHDR=$(ls /home/build/x-tools/*/bin/*flthdr | head -1)
S=$W/hfsutils
rm -rf $S && cp -a /hfs/hfsutils-3.2.6 $S
cp /hfs/floppysaver.c /hfs/fsave.c /hfs/fsave.h /hfs/hfsd.c $S/
cd $S
SYS="--sysroot=$W/sysroot-bb${RADIUS:+-radius}"
CPU_CFLAGS=${RADIUS:+-m68020 -msoft-float}
CPU_CFLAGS=${CPU_CFLAGS:--m68000}
OPT_CFLAGS=${RADIUS:+-O2}
OPT_CFLAGS=${OPT_CFLAGS:--Os}
export CC="${CROSS}gcc" AR="${CROSS}ar" RANLIB="${CROSS}ranlib"
export CFLAGS="$SYS $OPT_CFLAGS $CPU_CFLAGS -msep-data -fno-common -ffunction-sections -fdata-sections -DNUGGET=1 -std=gnu89 -Wno-implicit-int -Wno-implicit-function-declaration"
export LDFLAGS="$SYS $CPU_CFLAGS -msep-data -Wl,-elf2flt -Wl,-move-rodata -Wl,--gc-sections -Wl,-u,__mulsi3,-u,__divsi3,-u,__udivsi3,-u,__modsi3,-u,__umodsi3"
./configure --host=m68k-linux --build=x86_64-linux --without-tcl --without-tk >/dev/null
# (with floppysaver: an applet, sharing libhfs)
make -s hfsutil CLIOBJS="hattrib.o hcd.o hcopy.o hdel.o hformat.o hls.o hmkdir.o hmount.o hpwd.o hrename.o hrmdir.o humount.o hvol.o floppysaver.o fsave.o hfsd.o" \
  2>&1 | grep -E "error|undefined|warning: implicit" || true
$FLTHDR -s 12288 hfsutil >/dev/null
install -m 755 hfsutil $R/bin/hfsutil
for t in hattrib hcd hcopy hdel hdir hformat hls hmkdir hmount hpwd hrename hrmdir humount hvol floppysaver hfsd; do
  ln -sf hfsutil $R/bin/$t
done
echo "hfsutil: $(stat -c %s hfsutil) bytes"
