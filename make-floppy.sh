#!/bin/bash
# Nugget Linux for the Mac Plus. The same disks boot a real Plus, MAME,
# Snow and Mini vMac (the kernel finds out which: early.c, floppy.c).
#   ./make-floppy.sh       -> unified HD00_nugget_linux.hda (68000 + 68020/Radius)
#                             + unified HD20_apps.hda (NFAT universal apps) (default)
#   ./make-floppy.sh shell -> floppy/nugget-68k-800k.dsk: one 800K floppy,
#                             a shell and the desktop, no networking
#   ./make-floppy.sh set   -> floppy/nugget-68k-1.dsk and -2.dsk: the
#                             desktop with networking (EN/SC, DaynaPORT,
#                             SLIP), and nugget-68k-apps.dsk and -games.dsk,
#                             the apps and the games, for either drive once
#                             it's up
#   ./make-floppy.sh hd    -> floppy/nugget-68k-hd.dsk: the set and the
#                             apps on one hard disk, for a Floppy Emu in
#                             HD20 mode or Mini vMac; and nugget-68k-hd.hda,
#                             the same as a SCSI disk (BlueSCSI, Snow)
#   ./make-floppy.sh all   -> all of them
# Each floppy as .dsk (raw) and .image (DiskCopy 4.2). SPLIT=<bytes> caps
# disk 1, to test the swap. (Old forms: "plus", "plus set", "plus set hd".)
set -e
cd "$(dirname "$0")"

usage() {
  cat <<EOF
usage: $0 [target] [debug|--debug]

Targets:
  (none) | unified [all|68000|68020]  Unified auto-detecting HD00 + apps image (default)
  68000                               68000-only HD00 + HD20_apps_68000.hda
  68020                               68020/Radius-only HD00 + HD20_apps_68020.hda
  hd | set | shell | all              Legacy single-arch / floppy targets

Flags:
  debug | --debug                     Enable kernel printk, bootlog, and SCC serial console (ttyS0);
                                      outputs HD00_*_debug.hda so release images are never overwritten.
  -h | --help                         Show this help message.
EOF
}

ARGS=()
for arg in "$@"; do
  case "$arg" in
    debug|--debug) DEBUG=1 ;;
    -h|--help|help) usage; exit 0 ;;
    *) ARGS+=("$arg") ;;
  esac
done
DBG_SFX=${DEBUG:+_debug}

case "${ARGS[*]}" in
  ""|unified|"unified all"|"unified 68000"|"unified 68020") WHAT=unified; APPS_TARGET="${ARGS[1]:-${APPS:-all}}" ;;
  plus|mame|shell) WHAT=shell ;;
  "plus set"|"mame set"|"plus net"|set|net) WHAT=set ;;
  "plus set hd"|hd) WHAT=hd ;;
  "set hd") WHAT=sethd ;;	# (both from one build: all)
  68000) WHAT=only68000 ;;
  68020) WHAT=only68020 ;;
  all) WHAT=all ;;
  *) usage >&2; exit 1 ;;
esac
if [ $WHAT = all ]; then "$0" shell || exit 1; exec "$0" set hd; fi	# (a shell disk that failed stops it: make-dist.sh copied a broken one)
if [ $WHAT = only68000 ]; then
  echo "=== Building 68000 HD${DEBUG:+ (DEBUG)} + HD20_apps_68000.hda ==="
  DEBUG=${DEBUG:-} RADIUS= "$0" hd
  for d in ../nugbook ../nugsurf ../nugwiki; do
    [ -f "$d/Makefile" ] && make -C "$d" 68000 || true
  done
  cd floppy
  APP_ARCH=68000 ./mkapps-hda.sh build/apps ../../HD20_apps_68000.hda
  ls -lh HD00_nugget_linux_68000${DBG_SFX}.hda ../../HD20_apps_68000.hda
  exit 0
fi
if [ $WHAT = only68020 ]; then
  echo "=== Building 68020/Radius HD${DEBUG:+ (DEBUG)} + HD20_apps_68020.hda ==="
  DEBUG=${DEBUG:-} RADIUS=1 "$0" hd
  for d in ../nugbook ../nugsurf ../nugwiki; do
    [ -f "$d/Makefile" ] && make -C "$d" 68020 || true
  done
  cd floppy
  APP_ARCH=68020 ./mkapps-hda.sh build/apps ../../HD20_apps_68020.hda
  ls -lh HD00_nugget_linux_68020${DBG_SFX}.hda ../../HD20_apps_68020.hda
  exit 0
fi
if [ $WHAT = unified ]; then
  echo "=== Building unified HD00${DEBUG:+ (DEBUG)} (68000 + 68020/Radius 16) + apps ($APPS_TARGET) ==="
  mkdir -p floppy/build/unified
  DEBUG=${DEBUG:-} RADIUS= "$0" hd
  cp -f floppy/build/stream-hd.bin floppy/build/unified/hd-68k.bin
  cp -f floppy/build/romfs.bin floppy/build/unified/romfs-68k.bin
  rm -rf floppy/build/apps-68000 && cp -a floppy/build/apps floppy/build/apps-68000
  DEBUG=${DEBUG:-} RADIUS=1 "$0" hd
  cp -f floppy/build/stream-hd.bin floppy/build/unified/hd-020.bin
  cp -f floppy/build/romfs.bin floppy/build/unified/romfs-020.bin
  rm -rf floppy/build/apps-68020 && cp -a floppy/build/apps floppy/build/apps-68020
  # Build sibling apps for requested target(s) if present in parent workspace
  for d in ../nugbook ../nugsurf ../nugwiki; do
    [ -f "$d/Makefile" ] || continue
    case "$APPS_TARGET" in
      68000) make -C "$d" 68000 || true ;;
      68020) make -C "$d" 68020 || true ;;
      all)   make -C "$d" both  || true ;;
    esac
  done
  PY=${PY:-$PWD/.venv/bin/python}
  cd floppy
  $PY -I mkfloppy.py --header bootblock-header.bin --boot boot.bin --stage2 build/stage2.bin \
    --stream hd,DESKTOP,build/unified/hd-68k.bin --root build/unified/romfs-68k.bin \
    --kernel020 build/unified/hd-020.bin --root020 build/unified/romfs-020.bin \
    --size $((7 * 1024 * 1024)) --volname "Nugget HD" \
    --out nugget-68k-unified-hd.dsk
  UNIFIED_HDA="HD00_nugget_linux${DBG_SFX}.hda"
  python3 -I mkhda.py nugget-68k-unified-hd.dsk build/scsidrvr.bin "$UNIFIED_HDA"
  OUT_LIST="$UNIFIED_HDA"
  if [ "$APPS_TARGET" = all ]; then
    APP_ARCH=unified APPS_020_DIR=build/apps-68020 ./mkapps-hda.sh build/apps-68000 ../../HD20_apps.hda
    OUT_LIST="$OUT_LIST ../../HD20_apps.hda"
  elif [ "$APPS_TARGET" = 68000 ]; then
    APP_ARCH=68000 ./mkapps-hda.sh build/apps-68000 ../../HD20_apps_68000.hda
    OUT_LIST="$OUT_LIST ../../HD20_apps_68000.hda"
  elif [ "$APPS_TARGET" = 68020 ]; then
    APP_ARCH=68020 ./mkapps-hda.sh build/apps-68020 ../../HD20_apps_68020.hda
    OUT_LIST="$OUT_LIST ../../HD20_apps_68020.hda"
  fi
  ls -lh $OUT_LIST
  exit 0
fi
NET=; [ $WHAT = shell ] || NET=1
# HDROOT: on hard disk images, leave the root ROMfs on the disk (hd0root)
# instead of keeping it in RAM. Enabled by default for hd/sethd; set
# HDROOT=0 to keep the ROMfs in RAM.
if [ $WHAT = hd ] || [ $WHAT = sethd ]; then
  HDROOT=${HDROOT:-1}
  [ "$HDROOT" = 0 ] && HDROOT=
else
  HDROOT=
fi
# Python with machfs (HFS writer): python3 -m venv .venv && .venv/bin/pip install machfs
PY=${PY:-$PWD/.venv/bin/python}
SRC_VOL=${SRC_VOL:-$([ -d "$PWD/src/linux" ] && echo "$PWD/src" || echo macplus-src)}
VOLS="-v macplus-xtools:/home/build/x-tools -v macplus-work:/home/build/work -v $SRC_VOL:/src -v $PWD:/out -v $PWD/docker:/scripts -v $PWD/floppy:/floppy -v $PWD/userland:/userland -v $PWD/desktop:/desktop -v $PWD/hfs:/hfs -v $PWD/doom:/doom"

# The Nugget Linux banner at the top of the boot messages (edit asciilogo.txt;
# the userland build installs it too, for the console above the shell)
if [ -d "$PWD/src/linux" ]; then
  python3 -I mklogo.py asciilogo.txt > src/linux/arch/m68k/68000/macplus/nugget_logo.h
fi

# Great Borrow Car 6: all its art from a bought city tileset, kept out of
# the tree (GBC/City, git-ignored) -- the header made from it into the
# build's own folder, never kept; no tileset there, no game. The disks
# built here have it in them; the repository never does. (Made again only
# when it's older than the tileset or its maker: a minute's work.)
mkdir -p floppy/build
rm -f floppy/build/gbc_city.h
H=floppy/build/gbcity_art.h
if [ -d GBC/City ]; then
  if [ ! -s $H ] || [ userland/nugapp/mkgbcity.py -nt $H ] || [ -n "$(find GBC/City -newer $H -name '*.png')" ]; then
    python3 userland/nugapp/mkgbcity.py GBC/City > $H.new && mv $H.new $H || rm -f $H $H.new
  fi
else
  rm -f $H
fi

# Pre-build dithered wallpapers so build-userland.sh can include /wallpapers in romfs
if ls wallpapers 2>/dev/null | grep -qiE "\.(png|jpe?g)$"; then
  rm -rf floppy/build/wallpapers
  $PY -I floppy/mkwallpapers.py wallpapers floppy/build/wallpapers
fi

# image.bin (for MAME's direct boot, mame/boot-linux.lua) is the base system,
# or the set with the desktop disk 2.
docker run --rm -e CROSS=m68k-macplus-uclinux-uclibc- -e WHAT=$WHAT -e NET=$NET -e HDROOT=$HDROOT -e RADIUS=${RADIUS:-} -e RADIUS_VERBOSE=${RADIUS_VERBOSE:-} -e DEBUG=${DEBUG:-} -e NUGDESK=${NUGDESK:-} -e NUGDESK_CFLAGS="${NUGDESK_CFLAGS:-}" -e TOOLS=${TOOLS:-} -e PROF=${PROF:-} -e MACPLUS_QUIET=${MACPLUS_QUIET:-} -e NUGDESK_TEST=${NUGDESK_TEST:-} $VOLS macplus-build bash -c '
  set -e
  python3 -I /out/mklogo.py /out/asciilogo.txt > /src/linux/arch/m68k/68000/macplus/nugget_logo.h
  [ -d /home/build/work/sysroot-bb${RADIUS:+-radius} ] || /scripts/build-uclibc.sh | tail -1
  (set -o pipefail; /userland/build-userland.sh | grep -E "per-process|rootfs|WARNING")	# (a failed build stops here)
  if [ "$WHAT" != hd ] || [ -z "$HDROOT" ]; then
    HDROOT= /scripts/kbuild.sh 2>&1 | grep -iE "error|warning:" | grep -v -E "no previous prototype|retain. attribute ignored" || true
  fi
  if [ -n "$HDROOT" ]; then
    HDROOT=1 /scripts/kbuild.sh 2>&1 | grep -iE "error|warning:" | grep -v -E "no previous prototype|retain. attribute ignored" || true
  fi
  W=/home/build/work
  if [ -n "$NET" ]; then
    D=$W/rootfs-desktop${RADIUS:+-radius}
    # (NUGDESK_TEST=file, under floppy/: a test, never a release -- the
    # desktop started at the login, driven by that script, NUGDESK_SCRIPT
    # in nugdesk.c: deterministic in MAME, whose ADB mouse is not)
    if [ -n "$NUGDESK_TEST" ]; then
      rm -rf /tmp/rootd && cp -a $D /tmp/rootd && D=/tmp/rootd
      cp /floppy/$NUGDESK_TEST $D/etc/nugdesk.script
      printf "export NUGDESK_SCRIPT=/etc/nugdesk.script\n[ /proc/self/fd/0 -ef /dev/tty1 ] && [ ! -e /tmp/.t ] && : > /tmp/.t && exec /bin/nugdesk\n" >> $D/etc/profile
    fi
    if [ -n "$HDROOT" ]; then
      KH=$W/kbuild-nethd${RADIUS:+-radius}
      bss=0x$(${CROSS}nm $KH/vmlinux | awk "/ __bss_start\$/{print \$1}")
      ${CROSS}objcopy -O binary --pad-to=$bss $KH/vmlinux /tmp/hd-kernel.bin
      genromfs -f /floppy/build/romfs.bin -d "$D" -V macplus
      printf "hdroot: kernel %d bytes, romfs %d bytes (on disk)\n" $(stat -c %s /tmp/hd-kernel.bin) $(stat -c %s /floppy/build/romfs.bin)
    fi
    if [ "$WHAT" = hd ] && [ -n "$HDROOT" ]; then
      KERNEL=hd=/tmp/hd-kernel.bin /floppy/build.sh 2>&1 | grep -E "image|stage2|boot.bin|error"
    elif [ -n "$HDROOT" ]; then
      /scripts/mkimage.sh $D /out/image.bin
      KERNEL=hd=/tmp/hd-kernel.bin /floppy/build.sh desktop=/out/image.bin 2>&1 | grep -E "image|stage2|boot.bin|error"
    else
      /scripts/mkimage.sh $D /out/image.bin
      /floppy/build.sh desktop=/out/image.bin 2>&1 | grep -E "image|stage2|boot.bin|error"
    fi
    # the apps floppy'"'"'s programs: the Lisa'"'"'s (lisa/mkrootfs.sh), and FrogSurf
    # on the network (not the modem)
    A=/floppy/build/apps
    rm -rf $A && mkdir -p $A/Applications $A/Games
    B=/userland/nugapp/build-app.sh N=/userland/nugapp
    /userland/nugdesk-fonts.sh /tmp	# (Scribble'"'"'s text: font6x13.h)
    FPU=${RADIUS:+1} $B $A/Applications/Calculator $N/calculator.c
    STACK=6144 $B $A/Applications/NugIRC $N/nugirc.c
    CFLAGS=-I/tmp STACK=6144 $B $A/Applications/NugMUD $N/nugmud.c
    FPU=${RADIUS:+1} CFLAGS=-I/tmp STACK=6144 $B $A/Applications/Scribble $N/scribble.c
    python3 $N/mknugedit.py /userland/nugdesk.c /tmp/nugedit.c
    STACK=6144 $B $A/Applications/NugEdit /tmp/nugedit.c
    for g in Bricks:bricks Bubbles:bubbles Facets:facets Landmine:landmine; do
      CFLAGS=-I/tmp $B $A/Games/${g%%:*} $N/${g#*:}.c	# (-I/tmp: romfont.h needs font6x11.h)
    done
    $B $A/Games/Doubles $N/doubles.c $N/rowblit.S
    FPU=${RADIUS:+1} CFLAGS=-I/tmp $B $A/Games/Solitaire $N/solitaire.c $N/rowblit.S
    FPU=${RADIUS:+1} STACK=8192 $B $A/Games/LisaQuest $N/lisaquest.c
    CFLAGS=-I/tmp STACK=6144 $B "$A/Games/Legend of Moof" $N/moof.c $N/moofblit.S
    if [ -f /floppy/build/gbcity_art.h ]; then	# (made from the bought tileset: see above)
      CFLAGS="-I/tmp -I/floppy/build" STACK=6144 $B "$A/Games/Great Borrow Car 6" $N/gbcity.c $N/gbcview.S
    fi
    if [ -f /doom/build/image.bin ]; then	# (DOOM built: its launcher, on the hard disk alone)
      $B $A/Games/DOOM $N/bootdoom.c
    fi
    $B "$A/Games/Chuck-a Puck" $N/chuckapuck.c $N/puckspan.S
    CFLAGS=-I/tmp $B "$A/Games/Time Guy 3D" $N/raycast.c $N/rayfill.S
    CFLAGS=-I/tmp $B "$A/Games/Super Action Guy" $N/actionguy.c $N/agcopy.S
    CFLAGS="-I/tmp -O2 -DGB_JIT" $B "$A/Games/GB Emu" $N/nuggb.c $N/gbcore.c $N/gbjit.c $N/gbjit_s.S $N/gbdraw.S
    if [ -f /desktop/frogsurf/nxfrogsurf.c ]; then
      CFLAGS="-I$N/nx -I/desktop/frogsurf -I/desktop -I/tmp -DNUGNX_OFFSCREEN -include $N/nugstdio.h" \
        STACK=8192 $B $A/Applications/FrogSurf /desktop/frogsurf/nxfrogsurf.c \
        /desktop/frogsurf/fsp.c /desktop/frogsurf/url.c /desktop/frogsurf/doc.c /desktop/fmclient.c \
        $N/nugnx.c $N/nugstdio.c
    fi
    ls -l $A/Applications $A/Games | grep -v total
  else
    /scripts/mkimage.sh $W/rootfs${RADIUS:+-radius} /out/image.bin
    /floppy/build.sh base=/out/image.bin 2>&1 | grep -E "image|stage2|boot.bin|error"
  fi'
cd floppy
# FrogSurf's source isn't public; if not built from source, fetch/cache the
# prebuilt binary from the release apps disk (set NO_FROGSURF=1 to skip).
if [ $WHAT != shell ] && [ -z "$NO_FROGSURF" ] && [ ! -f build/apps/Applications/FrogSurf ]; then
  $PY -I fetch-frogsurf.py --out build/apps/Applications/FrogSurf || \
    echo "warning: could not fetch FrogSurf; continuing without it" >&2
fi
mk() {	# out.dsk [mkfloppy options]
  local out=$1; shift
  $PY -I mkfloppy.py --header bootblock-header.bin --boot boot.bin --stage2 build/stage2.bin "$@" --out $out
}
# (the user's Game Boy cartridges, if gbemu/ has any: a ROMs folder -- in
# the hard disks, never the repository; GBROMS: another folder of them)
ROMS=; ls ${GBROMS:-../gbemu}/*.gb >/dev/null 2>&1 && ROMS="--roms ${GBROMS:-../gbemu}"
# (the desktop's pictures, already built into build/wallpapers above)
if [ -d build/wallpapers ] && [ -z "$RADIUS" ]; then
  ROMS="$ROMS --wallpapers build/wallpapers"
fi
PFX=nugget-68k${RADIUS:+-radius}
if [ $WHAT = shell ]; then
  mk ${PFX}-800k.dsk --stream base,,build/stream-base.bin
  [ ! -f ${PFX}-800k-2.dsk ] || { echo "the shell disk no longer fits one floppy"; exit 1; }
  FILES="${PFX}-800k.dsk ${PFX}-800k.image"
else
  S="--stream desktop,DESKTOP,build/stream-desktop.bin"
  FILES="nugget-68k-apps.dsk nugget-68k-apps.image nugget-68k-games.dsk nugget-68k-games.image"
  if [ $WHAT != hd ]; then
    # (mkfloppy names disk 2 after disk 1: nugget-68k-2)
    mk ${PFX}.dsk $S ${SPLIT:+--split $SPLIT}
    mv ${PFX}.dsk ${PFX}-1.dsk && mv ${PFX}.image ${PFX}-1.image
    FILES="${PFX}-1.dsk ${PFX}-1.image ${PFX}-2.dsk ${PFX}-2.image $FILES"
  fi
  if [ $WHAT != set ]; then
    if [ -n "$HDROOT" ]; then
      HDS="--stream hd,DESKTOP,build/stream-hd.bin --root build/romfs.bin"
    else
      HDS="$S"
    fi
    # (DOOM, if it's been built -- doom/make-doom-image.sh, from a WAD that
    # isn't ours to pass on: its own system, booted from the desktop's
    # "Boot into DOOM"; the disk then 10 MB)
    if [ -n "$RADIUS" ]; then
      # Radius uses dedicated HD20_apps_68020.hda (/apps) and /wallpapers in romfs:
      # keep HD00 lean with just kernel + romfs.bin.
      mk ${PFX}-hd.dsk $HDS --size $((3 * 1024 * 1024)) --volname "Nugget HD"
    elif [ -f ../doom/build/image.bin ]; then
      mk ${PFX}-hd.dsk $HDS --size $((10 * 1024 * 1024)) --volname "Nugget HD" --apps build/apps --alt DOOM,../doom/build/image.bin $ROMS
    else
      mk ${PFX}-hd.dsk $HDS --size $((5 * 1024 * 1024)) --volname "Nugget HD" --apps build/apps $ROMS
    fi
    # the same as a SCSI disk (BlueSCSI, Snow, MAME): its driver, then that
    HDA=${RADIUS:+HD00_nugget_linux_68020${DBG_SFX}.hda}
    HDA=${HDA:-HD00_nugget_linux_68000${DBG_SFX}.hda}
    python3 -I mkhda.py ${PFX}-hd.dsk build/scsidrvr.bin $HDA
    FILES="${PFX}-hd.dsk $HDA $FILES"
  fi
  if [ $WHAT != hd ] || [ -z "$RADIUS" ]; then
    $PY -I mkappsdisk.py build/apps nugget-68k-apps.dsk Applications Apps
    NOFLOPPY="DOOM" $PY -I mkappsdisk.py build/apps nugget-68k-games.dsk Games Games	# (DOOM: the hard disk's only)
  else
    FILES="${PFX}-hd.dsk $HDA"
  fi
fi
ls -l $FILES
[ -d ../minivmac ] && cp $FILES ../minivmac/ || true	# (Mini vMac boots its disk1.dsk)
