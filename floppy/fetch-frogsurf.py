#!/usr/bin/env python3
"""Fetch and cache the prebuilt FrogSurf binary from a Nugget Linux release.

FrogSurf's source isn't in the public repository, so builds from source omit
it unless a prebuilt binary is provided. This script checks (in order):
  1. Cached binary at desktop/frogsurf/FrogSurf (gitignored)
  2. Local floppy/nugget-68k-apps.dsk (if present and containing FrogSurf)
  3. Latest ActionRetro/nugget-linux GitHub release asset nugget-68k-apps.dsk
     (falling back to v0.6 if the GitHub API is unavailable)

Usage:
  .venv/bin/python -I floppy/fetch-frogsurf.py [--out PATH] [--force]
"""
import argparse
import json
import os
import shutil
import sys
import urllib.error
import urllib.request

import machfs

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEFAULT_CACHE = os.path.join(REPO_ROOT, 'desktop', 'frogsurf', 'FrogSurf')
DEFAULT_DSK = os.path.join(REPO_ROOT, 'floppy', 'nugget-68k-apps.dsk')
RELEASES_API = 'https://api.github.com/repos/ActionRetro/nugget-linux/releases'
FALLBACK_URL = (
    'https://github.com/ActionRetro/nugget-linux/releases/download/'
    'v0.6/nugget-68k-apps.dsk'
)
ASSET_NAME = 'nugget-68k-apps.dsk'
USER_AGENT = 'nugget-linux-fetch-frogsurf/1.0'


def is_bflt(data):
    return isinstance(data, (bytes, bytearray)) and data[:4] == b'bFLT'


def extract_from_dsk_bytes(dsk_bytes):
    vol = machfs.Volume()
    vol.read(dsk_bytes)
    apps = vol.get('Applications')
    if not isinstance(apps, machfs.Folder):
        return None
    entry = apps.get('FrogSurf')
    if not isinstance(entry, machfs.File):
        return None
    data = bytes(entry.data)
    return data if is_bflt(data) else None


def find_release_url():
    req = urllib.request.Request(
        RELEASES_API,
        headers={'User-Agent': USER_AGENT, 'Accept': 'application/vnd.github+json'},
    )
    try:
        with urllib.request.urlopen(req, timeout=15) as resp:
            releases = json.loads(resp.read().decode('utf-8'))
        for rel in releases:
            for asset in rel.get('assets', []):
                if asset.get('name') == ASSET_NAME and asset.get('browser_download_url'):
                    return asset['browser_download_url'], rel.get('tag_name', 'unknown')
    except Exception as exc:
        print(f'fetch-frogsurf: GitHub API lookup failed ({exc}); using fallback URL',
              file=sys.stderr)
    return FALLBACK_URL, 'v0.6'


def download_bytes(url):
    req = urllib.request.Request(url, headers={'User-Agent': USER_AGENT})
    with urllib.request.urlopen(req, timeout=60) as resp:
        return resp.read()


def write_atomic(path, data):
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    tmp = path + '.tmp'
    with open(tmp, 'wb') as f:
        f.write(data)
    os.chmod(tmp, 0o755)
    os.replace(tmp, path)


def main():
    ap = argparse.ArgumentParser(description='Fetch and cache prebuilt FrogSurf binary.')
    ap.add_argument('--cache', default=DEFAULT_CACHE, help='Cache path for FrogSurf binary')
    ap.add_argument('--dsk', default=DEFAULT_DSK, help='Local nugget-68k-apps.dsk to check first')
    ap.add_argument('--out', help='Optional destination path to copy FrogSurf to')
    ap.add_argument('--force', action='store_true', help='Re-download from GitHub release')
    args = ap.parse_args()

    data = None
    if not args.force and os.path.isfile(args.cache):
        cached = open(args.cache, 'rb').read()
        if is_bflt(cached):
            data = cached
            print(f'fetch-frogsurf: using cached {args.cache} ({len(data)} bytes)')

    if data is None and not args.force and args.dsk and os.path.isfile(args.dsk):
        try:
            extracted = extract_from_dsk_bytes(open(args.dsk, 'rb').read())
            if extracted:
                write_atomic(args.cache, extracted)
                data = extracted
                print(f'fetch-frogsurf: extracted FrogSurf ({len(data)} bytes) from {args.dsk} -> {args.cache}')
        except Exception as exc:
            print(f'fetch-frogsurf: could not read {args.dsk} ({exc})', file=sys.stderr)

    if data is None:
        url, tag = find_release_url()
        print(f'fetch-frogsurf: downloading {ASSET_NAME} ({tag}) from {url}...')
        try:
            dsk_bytes = download_bytes(url)
        except Exception as exc:
            print(f'fetch-frogsurf: download failed: {exc}', file=sys.stderr)
            return 1
        extracted = extract_from_dsk_bytes(dsk_bytes)
        if not extracted:
            print(f'fetch-frogsurf: FrogSurf not found in downloaded {ASSET_NAME}', file=sys.stderr)
            return 1
        write_atomic(args.cache, extracted)
        data = extracted
        print(f'fetch-frogsurf: cached FrogSurf ({len(data)} bytes) at {args.cache}')

    if args.out:
        os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
        shutil.copy2(args.cache, args.out)
        os.chmod(args.out, 0o755)
        print(f'fetch-frogsurf: installed -> {args.out}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
