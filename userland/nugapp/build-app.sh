#!/bin/bash
# Runs in the macplus-build container: an app of the desktop's own (the
# SDK's, nugapp.h), for the Plus and the Lisa alike.
#   build-app.sh OUT SOURCE.c...    (OUT: the program; the library's added)
#   (CFLAGS: more options, -D and -I; nugmodem.c and nugnx.c, the modem and
#   the Nano-X part, are sources to name when used)
# The thread-free uClibc (as BusyBox), no stdio in the library; the stack
# 4 KB (-s: more if the app needs it); the last 8 bytes NP_TRAILER, which
# tells the desktop it's an app, not a command for a terminal.
set -e
OUT=$1; shift
W=/home/build/work
CROSS=m68k-macplus-uclinux-uclibc-
FLTHDR=$(ls /home/build/x-tools/*/bin/*flthdr | head -1)
D=$(dirname "$0")
# (memcpy, memmove, memset by hand, ahead of uClibc's: assembled apart,
# without the app's CFLAGS -- FrogSurf's -include is C)
STR=/tmp/str68000-$$.o
SYSROOT=$W/sysroot-bb${RADIUS:+-radius}
OPT_CFLAGS=${RADIUS:+-O2}
OPT_CFLAGS=${OPT_CFLAGS:--Os}
if [ -n "$RADIUS" ] && [ -n "$FPU" ]; then
  CPU_CFLAGS="-m68020 -m68881"
elif [ -n "$RADIUS" ]; then
  CPU_CFLAGS="-m68020 -msoft-float"
else
  CPU_CFLAGS="-m68000"
fi
${CROSS}gcc $CPU_CFLAGS -c -o $STR $D/../str68000.S
${CROSS}gcc --sysroot=$SYSROOT -I$D $CFLAGS $OPT_CFLAGS $CPU_CFLAGS -msep-data -fno-common \
  -ffunction-sections -fdata-sections -Wl,--gc-sections -Wl,-elf2flt -Wl,-move-rodata \
  -Wl,-u,__mulsi3,-u,__divsi3,-u,__udivsi3,-u,__modsi3,-u,__umodsi3 \
  -o "$OUT" "$@" $D/nugapp.c $STR
rm -f $STR
# A word or byte taken from a5@(n), a GOT slot of 4 bytes, is gcc's bug
# (seen narrowing a pointer difference to a short: the slot's high word,
# not its low): refuse the program rather than run it. (Only a slot's
# start, n a multiple of 4: strings in the code disassemble as anything,
# so a constant's label's (.LC) are passed over --
# and not a5@(n)@(m), memory indirect, the 68020's: text, never our code.)
if ${CROSS}objdump -d "$OUT.gdb" |
   awk '/^[0-9a-f]+ </ { s = $2 ~ /^<\.L/ } !s' |	# (not a constant's: .LC strings)
   grep -E '\s[a-z]+[wb]\s+%a5@\([0-9]*[02468]\)' |
   grep -vE '%a5@\([0-9]*\)@' |
   awk '{ if (match($0, /%a5@\([0-9]+\)/)) { n = substr($0, RSTART + 5, RLENGTH - 6) + 0; if (n % 4 == 0) { print; f = 1 } } } END { exit !f }'; then
  echo "build-app.sh: $OUT: gcc used part of a GOT slot (above): rework the C" >&2
  rm -f "$OUT" "$OUT.gdb"
  exit 1
fi
# (its symbols kept, for the profiler: mame/profsum.py -- or beside it,
# KEEP_SYMS set: sdk/build.sh's)
if [ -d /floppy/build ]; then
  mkdir -p /floppy/build/syms && mv -f "$OUT.gdb" "/floppy/build/syms/$(basename "$OUT").gdb"
elif [ -n "$KEEP_SYMS" ]; then
  :
else
  rm -f "$OUT.gdb"
fi
$FLTHDR -s ${STACK:-4096} "$OUT" >/dev/null
printf 'NUGAPP1\n' >> "$OUT"
