#!/bin/bash
# Build a read/write FAT32 BlueSCSI Apps image (HD20_apps.hda) on macOS.
#
# Usage:
#   ./floppy/mkapps-hda.sh [APPS_BUILD_DIR] [OUT_IMG] [SIZE_MB]
#
# Populates:
#   /             <- Applications/* (plus sibling NugWiki, NugBook, nugsurf if present)
#   /Games/       <- Games/*
# Mounted read/write at /apps on Nugget Linux (scsi2).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_ARCH="${APP_ARCH:-68020}"
APPS_DIR="${1:-$SCRIPT_DIR/build/apps}"
if [ "$APP_ARCH" = "unified" ]; then
	DEFAULT_OUT="$SCRIPT_DIR/../../HD20_apps.hda"
else
	DEFAULT_OUT="$SCRIPT_DIR/../../HD20_apps_${APP_ARCH}.hda"
fi
OUT_IMG="${2:-$DEFAULT_OUT}"
SIZE_MB="${3:-${APPS_SIZE_MB:-64}}"
VOLNAME="NUGAPPS"

if [ ! -d "$APPS_DIR" ]; then
	echo "Error: apps build dir not found: $APPS_DIR" >&2
	exit 1
fi

export COPYFILE_DISABLE=1

DEV=""
MNT=""
cleanup() {
	if [ -n "${DEV:-}" ]; then
		sync || true
		hdiutil detach "$DEV" >/dev/null 2>&1 || hdiutil detach -force "$DEV" >/dev/null 2>&1 || true
	fi
}
trap cleanup EXIT INT TERM

TMP="${OUT_IMG}.new.$$"
rm -f "$TMP"
mkdir -p "$(dirname "$OUT_IMG")"

echo "Creating $OUT_IMG (${SIZE_MB} MiB FAT32) ..."
dd if=/dev/zero of="$TMP" bs=1048576 count="$SIZE_MB" status=none
DEV=$(hdiutil attach -nomount -imagekey diskimage-class=CRawDiskImage "$TMP" | awk 'NR==1 {print $1}')
if ! diskutil eraseDisk FAT32 "$VOLNAME" MBRFormat "$DEV" >/dev/null 2>&1; then
	echo "Error: diskutil eraseDisk FAT32 failed for $DEV" >&2
	exit 1
fi
hdiutil detach "$DEV" >/dev/null
DEV=""

OUT=$(hdiutil attach -imagekey diskimage-class=CRawDiskImage "$TMP")
DEV=$(echo "$OUT" | awk 'NR==1 {print $1}')
MNT=$(echo "$OUT" | awk '/\/Volumes\// {sub(/^.*\/Volumes\//, "/Volumes/"); print; exit}')
if [ -z "$MNT" ] || [ ! -d "$MNT" ]; then
	echo "Error: failed to mount $TMP" >&2
	echo "$OUT" >&2
	exit 1
fi

if [ "$APP_ARCH" = "unified" ]; then
	APPS_020_DIR="${APPS_020_DIR:-$SCRIPT_DIR/build/apps-68020}"
	merge_dir() {
		local sub="$1" dst="$2"
		mkdir -p "$dst"
		for f in "$APPS_DIR/$sub"/* "$APPS_020_DIR/$sub"/*; do
			[ -f "$f" ] || continue
			local name="$(basename "$f")"
			[ -e "$dst/$name" ] && continue
			python3 "$SCRIPT_DIR/mkfat.py" "$dst/$name" "$APPS_DIR/$sub/$name" "$APPS_020_DIR/$sub/$name"
		done
	}
	[ -d "$APPS_DIR/Applications" ] || [ -d "$APPS_020_DIR/Applications" ] && merge_dir Applications "$MNT"
	[ -d "$APPS_DIR/Games" ] || [ -d "$APPS_020_DIR/Games" ] && merge_dir Games "$MNT/Games"
else
	if [ -d "$APPS_DIR/Applications" ]; then
		cp -f "$APPS_DIR/Applications"/* "$MNT"/ 2>/dev/null || true
	fi
	if [ -d "$APPS_DIR/Games" ]; then
		mkdir -p "$MNT/Games"
		cp -f "$APPS_DIR/Games"/* "$MNT/Games"/ 2>/dev/null || true
	fi
fi

# Also include sibling user apps if already built in workspace (arch-matched or unified NFAT)
WS="$(cd "$SCRIPT_DIR/../.." && pwd)"
if [ "$APP_ARCH" = "unified" ]; then
	for spec in "NugWiki:$WS/nugwiki/NugWiki" "NugBook:$WS/nugbook/NugBook" "NugSurf:$WS/nugsurf/nugsurf"; do
		name="${spec%%:*}"; base="${spec#*:}"
		b68k="${base}-68000"; b020="${base}-68020"
		[ -f "$b68k" ] || b68k=""
		[ -f "$b020" ] || b020=""
		if [ -n "$b68k" ] || [ -n "$b020" ]; then
			python3 "$SCRIPT_DIR/mkfat.py" "$MNT/$name" "$b68k" "$b020"
		fi
	done
elif [ "$APP_ARCH" = "68000" ]; then
	[ -f "$WS/nugwiki/NugWiki-68000" ] && cp -f "$WS/nugwiki/NugWiki-68000" "$MNT/NugWiki"
	[ -f "$WS/nugbook/NugBook-68000" ] && cp -f "$WS/nugbook/NugBook-68000" "$MNT/NugBook"
	[ -f "$WS/nugsurf/nugsurf-68000" ] && cp -f "$WS/nugsurf/nugsurf-68000" "$MNT/NugSurf"
else
	if [ -f "$WS/nugwiki/NugWiki-68020" ]; then cp -f "$WS/nugwiki/NugWiki-68020" "$MNT/NugWiki"
	elif [ -f "$WS/nugwiki/NugWiki" ]; then cp -f "$WS/nugwiki/NugWiki" "$MNT/NugWiki"; fi
	if [ -f "$WS/nugbook/NugBook-68020" ]; then cp -f "$WS/nugbook/NugBook-68020" "$MNT/NugBook"
	elif [ -f "$WS/nugbook/NugBook" ]; then cp -f "$WS/nugbook/NugBook" "$MNT/NugBook"; fi
	if [ -f "$WS/nugsurf/nugsurf-68020" ]; then cp -f "$WS/nugsurf/nugsurf-68020" "$MNT/NugSurf"
	elif [ -f "$WS/nugsurf/nugsurf" ]; then cp -f "$WS/nugsurf/nugsurf" "$MNT/NugSurf"; fi
fi

# Built-in nugdesk applets as lightweight stubs so they appear in /apps,
# can be moved into folders, renamed, or hidden in App Manager
for b in NugEdit NugMon NugTerm; do
	printf 'NUGBUILTIN:%s\n' "$b" > "$MNT/$b"
done

# Pre-configured index file so nugdesk loads the Apps menu in a single sector read
(
	cd "$MNT"
	for f in *; do
		[ -f "$f" ] && printf '%s\n' "$f"
	done
	for d in */; do
		[ -d "$d" ] || continue
		d="${d%/}"
		for f in "$d"/*; do
			[ -f "$f" ] && printf '%s\n' "$f"
		done
	done
) | LC_ALL=C sort > "$MNT/.apps.idx"

find "$MNT" -name '._*' -delete 2>/dev/null || true
sync
hdiutil detach "$DEV" >/dev/null
DEV=""
MNT=""

mv "$TMP" "$OUT_IMG"
echo "wrote $OUT_IMG ($(ls -lh "$OUT_IMG" | awk '{print $5}'))"
