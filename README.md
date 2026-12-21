# Nugget Linux

[![Nugget Linux on a Mac Plus (video)](https://img.youtube.com/vi/66Vu42qfWV4/maxresdefault.jpg)](https://youtu.be/66Vu42qfWV4)

Nugget Linux 68K 0.6: mainline Linux on a stock compact Mac -- the Macintosh
Plus, SE or Classic: a 68000 at 7.83 MHz with no MMU and 4 MB of RAM,
booting from 800K floppies or a hard disk. It has a shell, networking and a
small desktop with a mashup of Mac, Lisa and NeXT styling.

![Nugget Linux](nugget-penguin.png)

## What you need

- A Macintosh Plus, SE or Classic (the SE's and Classic's ADB keyboard and
  mouse work too) with 4 MB of RAM. The boot disks check for this and stop
  with a message if there's less.
- An 800K floppy drive. A second (external) drive makes installing easier;
  a Floppy Emu works as either drive.
- For networking (optional), one of:
  - an Asante EN/SC SCSI Ethernet adapter,
  - a DaynaPORT SCSI/Link Ethernet adapter, or what emulates one (a BlueSCSI
    v2 in its network mode), or
  - SLIP over a serial cable on the printer port.

It also runs in emulators: [Snow](https://snowemu.com) (its absolute mouse,
its DaynaPORT, SLIP on its printer port), Mini vMac (its mouse and its disk:
the hard disk image), and MAME.

## The disks

Ready-made disk images are on the [Releases](../../releases) page. The same
disks boot a real Mac and the emulators (`./make-dist.sh` builds them all
into `dist/`). There are three ways to run it:

| Disks | What you get |
|---|---|
| `nugget-68k-800k.dsk` | One 800K floppy: a BusyBox shell and the desktop. No networking. |
| `nugget-68k-1.dsk` + `nugget-68k-2.dsk` | Two 800K floppies: the desktop with networking. Boot disk 1; it asks for disk 2. |
| `nugget-68k-hd.dsk` | The same system on one hard disk image, for a Floppy Emu in HD20 mode or Mini vMac: no disk 2, no unpacking, and the apps and games on it too (Linux reads it as `/dev/hd0`; the desktop shows it as "Nugget HD" and keeps its settings there). |
| `nugget-68k-hd.hda` | The same disk as a SCSI hard disk, for a BlueSCSI (name it `HD00_512.hda` for SCSI ID 0) or Snow. It carries its own small Mac OS driver, so the Mac's ROM boots from it. |
| `nugget-68k-apps.dsk` | The apps, on an 800K floppy of their own: put it in either drive once the desktop is up. |
| `nugget-68k-games.dsk` | The games, on a floppy of their own: in the other drive (or swapped in), they join the Apps menu's Games. |

Each floppy also comes as a DiskCopy 4.2 `.image`. In emulators: MAME and
Snow boot the floppies or the SCSI disk (`.hda`), Mini vMac the 800K
floppy or the hard disk image (`.dsk`).

The networking kernel is too big for one floppy, which is why the
networking desktop needs two disks (or the hard disk image).

Write the images to 800K floppies, or load them in a Floppy Emu, and boot
the Mac from disk 1 (or the HD20 image). Once it's running, `nuggetinstall`
at the shell, or the NuggetInstall app on the desktop, copies the disks onto
blank floppies.

At the shell, type `desktop` to start the desktop. For Ethernet,
`eth-up 192.168.1.250` (your own address) or the Network control panel on
the desktop; for SLIP on the printer port, `net-up`. The network icon in
the menu bar, left of the clock, is solid while a connection is up, and a
click on it opens the Network panel.

## The desktop

NugDesk is a custom ultra-light desktop, one program that draws straight to
the screen. It has:

- a Finder-like file manager that reads and writes Mac (HFS) floppies, with
  a View menu, a Trash that keeps what's put in it until it's emptied, and
  a RAM disk; it's also the **File Browser** app (folder icon) in NugLaunch
  and the dock. As the File Browser it has File/Edit/View menus (New Window,
  New Folder, Close, Rename, Cut, Copy, Paste, Delete, Select All and the
  icon/list/sort views), and right-click (or Ctrl-click) popup menus on items
  (Rename, Copy, Cut, Paste, Delete) and on empty space (New Folder, Paste).
  File operations use a file clipboard, and File > New Window opens another
  folder window to drag files between
- right-click (or Ctrl-click) support throughout: a dock icon's popup removes
  a pinned app (Remove App from Dock) or pins a running unpinned one (Pin to
  Dock); apps can put up their own context menus too (the SDK's NUG_CONTEXT
  event and nug_context_item/nug_context_show)
- each app's own menu bar while it's in front
- opening an app that's already running brings its window (or minimized dock
  icon) to the front instead of starting another copy; an SDK app can opt into
  multiple instances with `NUG_MULTI`
- windows have close and minimize boxes at the left of the title bar; title
  bar double-click defaults to Window Shade (keeping just the title bar), and
  can be set to Maximize or Minimize in Settings
- an auto-hiding dock at the bottom shows pinned app shortcuts and running
  apps, with a label strip above it naming the highlighted app; it appears
  when the pointer is pushed past the screen's bottom edge (optionally with
  Command, Option or Shift held), and can be pinned always-visible in
  Settings; its auto-hide, activation modifier and double-click action live
  on the Dock page. The dock's **Edit** button enters a modal edit mode with a dithered
  desktop: add up to 10 apps via the + slots, select an app to move it left
  or right or remove it, then **Save** or **Cancel**
- the triangle menu lists the currently running apps above Empty Trash, so
  picking one brings its window to the front
- NugLaunch: Command-Space opens a small box at the top to launch an app by
  typing part of its name (Enter starts the top match; Up and Down choose
  another; Escape or a click outside closes it). With nothing typed it lists
  the running apps, as the triangle menu does, and Enter switches to the chosen
  one. The most-used apps come first (ties alphabetically), kept in
  `~/.config/nugdesk/nuglaunch`; Settings' Desktop page can reset them.
- built in: NugTerm (a terminal), NugMon (a system monitor), Floppy Saver,
  NuggetInstall, and the Network, Settings and Wallpaper control panels
- Settings is a tabbed panel (as NugWiki's): Date & Time, Sound, Screensaver,
  Mouse speed, Dock (auto-hide, brief peek, dock activate modifier and title
  bar double-click action), and Desktop (Wallpaper and Network).
  The Screensaver page has
  a minutes box (0: never) with up/down arrows, a scrollable list of
  screensavers with a Preview button, and settings under it for the chosen
  one: Flashing Bars (bars, speed alternating the colours), Bouncing Ball
  (speed, ball size), Lightspeed (stars/lines, speed: streaks flying out
  from the middle) and Checkerboard (flip speed and amount of flips per
  size; it always cycles 1, 2, 4, 8, 16, 32 and back down through 2). They
  move or alternate full-screen to protect old CRTs; any mouse move, click
  or key wakes the desktop.
  On the Desktop page, **Boot into NugDesk on startup** mounts Home first at
  boot, skips the banner and other TTY startup text, and starts NugDesk from
  the tty1 login shell. Quit Desktop still leaves a shell for that boot.
- the Plus ROM's own Chicago font and cursors
- wallpaper: a desktop pattern, or a picture from the hard disk's Wallpapers
  folder (any MacPaint document; the disk comes with a set of dithered
  photos)
- windows dragged to the screen's left or right edge fill that half, with a
  bar between two of them to share the screen; dragged away, a window goes
  back to its size
- sound (with the networking set): the games' effects and jingles, an alert
  sound chosen in Settings, and the volume there too or from the speaker in
  the menu bar (a slider under it; the speaker crossed out when it's off)

The apps and games live on a disk, in its Applications and Games folders:
Calculator, NugEdit (a text editor), Scribble (a
paint program), FrogSurf, NugIRC (an IRC client), NugMUD (a MUD client), Bricks, Bubbles,
Chuck-a-Puck, Doubles, Facets, GB Emu (a Game Boy emulator, its code
translated for the 68000 as it runs: homebrew games from a ROMs folder in
the hard disk's Games, in a window or full screen; the Plus's -- the
release's hard disk comes with The Horrible Demon 2, a public-domain
homebrew; add your own), DOOM (on the hard disk: its
"Boot into DOOM" restarts the Mac into it), Great Borrow Car 6 (a top-down city:
walk about, borrow any vehicle, drive it; the Plus's, and only in builds
made with its tileset), Landmine, Legend of Moof (an action
dungeon: rescue Moof, the famous dog wizard, from Dark Lord Klank and the
Minions of Eep, ten floors down; the Plus's), LisaQuest (a roguelike),
Solitaire, Super Action Guy (a platformer) and Time Guy 3D. With that disk in a drive they're in
NugLaunch or the dock; each runs from a copy on the
RAM disk.

Settings saved from the desktop go in a `NugPrefs` folder on a Mac floppy
and come back when that disk is inserted.

NugIRC connects to Libera.Chat, OFTC, EFnet, Undernet, IRCnet or Rizon
(its Servers menu: plain connections on port 6667, as the Plus has no
SSL), or a server of your own (Custom...), with each channel's users at
the right and a Find Channels window for the busiest channels or a
search. A channel's topic shows under the status line. Its windows can be resized, with scroll bars for the talk, the
users and the channels found, and File > New Window shows another channel
beside the first (up to three). File > Settings has your nickname and a
second choice, your real name, a quit message, times on lines, joins and
quits shown or not, a beep when your nickname's said, connecting again
when the line drops, and the ten servers in the Servers menu, each with a
server password (for a bouncer), a NickServ password (sent by SASL where
the server has it) and channels to join. They're kept on the apps disk
(`NugPrefs:IRC`, passwords too, as plain text), and it connects to the last
server when it next opens. It needs the networking set.

NugMUD is a MUD client. It draws its text itself, in one of four
fonts that come with it (6x10, 6x13, 7x14 and 8x16), with the bold,
underline and inverse the MUD sends (and colored text bold, if you like),
black on white or white on black. Its map window draws each room as you
walk into it, from the room numbers and exits the MUD sends (GMCP or
MSDP), or else from the room's name and its "Exits:" line; click a room
to walk there, and each world's map is kept. It also has saved worlds
(a character and password sent when the MUD asks), aliases, triggers
(send something, bold the line, beep, or hide it), speedwalks (`.3n2e`),
the commands you've typed on Up and Down, and a session log saved onto
the apps disk (NugMUD Logs). It needs the networking set.

NugTerm keeps about 300 lines that have scrolled off the top, shown again
with its scroll bar. Drag to select (double-click for a word), then Copy;
its View menu has standard window sizes, Clear Screen, Clear Scrollback,
Reset, and settings kept with the desktop's: a beep for the bell (the
Plus's speaker), an underline cursor, whether typing scrolls back to the
bottom, white on black or black on white, bold and colored text shown bold,
and a translucent background with the desktop showing through. File > Save Text As saves everything it's kept. The single
shell floppy's NugTerm has the scrollback but no menu bar.

FrogSurf is a web browser that uses FrogFind. Its source isn't in this
repository, so a build from this source leaves it out; the release disks
include it.

See [desktop/README.md](desktop/README.md) for how the desktop works.

## Writing your own apps

The desktop has an SDK. [sdk/README.md](sdk/README.md) is the guide: setting
up, a first app, how the desktop and the 68000 shape what you write, and
full-screen games. `sdk/build.sh` builds an app, and `sdk/mkdisk.py` puts
it on a floppy image. For an app's icon, drop a 32x32 (or larger) PNG or
BMP at `icons/<appname>-tile.png` / `.bmp` and run `python3 desktop/mkwmicons.py`
before rebuilding the desktop (see the SDK guide's "App icons").

## Building

The build runs in Docker. On macOS the Linux kernel tree needs a
case-sensitive volume.

1. Build the image and the toolchain (crosstool-ng, m68k uClinux with
   uClibc-ng and elf2flt):
   ```sh
   docker build -t macplus-build docker
   docker run --rm -v macplus-xtools:/home/build/x-tools -v macplus-work:/home/build/work \
     -v $PWD/docker:/scripts macplus-build /scripts/build-toolchain.sh
   ```
2. Get the third-party sources into the places the build expects, and apply
   our patches:
   - `src/linux`: [crmaykish/mackerel-linux](https://github.com/crmaykish/mackerel-linux)
     at commit `4fa7985a3` (Linux 7.3.5), plus
     `patches/linux-7.3.5-macplus.patch`
   - `desktop/microwindows`: [ghaerr/microwindows](https://github.com/ghaerr/microwindows)
     at `3b20527`, plus `desktop/microwindows.patch`
   - `hfs/hfsutils-3.2.6`: hfsutils 3.2.6 (see [hfs/README.md](hfs/README.md)),
     plus `hfs/hfsutils.patch`
   - BusyBox is downloaded by the build.
3. A Python with machfs, for writing HFS:
   `python3 -m venv .venv && .venv/bin/pip install machfs`
4. Build:
   ```sh
   ./make-floppy.sh shell  # floppy/nugget-68k-800k.dsk
   ./make-floppy.sh set    # floppy/nugget-68k-1.dsk, -2.dsk, nugget-68k-apps.dsk and -games.dsk
   ./make-floppy.sh hd     # floppy/nugget-68k-hd.dsk and .hda (and the apps and games floppies)
   ./make-dist.sh          # all of them, in dist/
   ```
   `MACPLUS_QUIET=1` in front boots quietly: a status line under the bar
   instead of the kernel's messages
   (they're always in `dmesg`). The `mame/` directory has the test scripts.

## Where things are

| Directory | What's in it |
|---|---|
| `patches/` | The kernel changes: the Mac Plus platform, the floppy (IWM), serial, SCSI Ethernet, keyboard, mouse and framebuffer drivers |
| `doom/` | DOOM for the Plus: a port of Doom64KB that runs on the bare machine, booted from the hard disk |
| `wallpapers/` | The desktop's pictures, as photos (the build dithers them into MacPaint documents) |
| `floppy/` | The boot blocks, the second-stage loader, and the disk image writer |
| `userland/` | The BusyBox configuration and patches, and our own commands (`nuggetinstall`, `eth-up`, `fetch` ...) |
| `desktop/` | The desktop: our apps and our changes to Microwindows |
| `hfs/` | Mac disk support (libhfs) and Floppy Saver |
| `docker/` | The build image and toolchain |
| `mame/` | Emulator tests and profiling scripts |
| `sdk/` | For writing your own apps and games: the developer guide, build and disk scripts, templates |
| `asante/` | Notes from working out the Asante EN/SC's protocol |
| `slip/` | A SLIP gateway for testing networking |

## Credits

- The 68000 port this started from is Colin Maykish's
  [Mackerel-08](https://github.com/crmaykish/mackerel-linux).
- The DaynaPORT driver and the emulators' absolute mouse are from Benjamin
  Herrenschmidt's ([ozbenh](https://github.com/ozbenh)) pull requests #5 and #7.
- Linux, BusyBox, uClibc-ng, Microwindows (Nano-X) and hfsutils are the work of
  their authors, under their own licenses.
- Time Guy 3D's officer is by Nmn; its walls, other foes, weapons, pickups
  and HUD face are free-to-use art, most from [OpenGameArt](https://opengameart.org).
- Super Action Guy's art is Kenney's [1-Bit Platformer Pack](https://kenney.nl) (CC0),
  with tiles cut from the "monochrome caves" scene (public domain).
- Legend of Moof's hero, rat, slime, bat, walls, floors and things are a
  CC0 dungeon pack; its other Minions of Eep are Cole Foster's
  [Small Strangers](https://colefoster.itch.io/small-strangers-gb-studio-monsters)
  (used in the game under its license); Moof, Dark Lord Klank and the
  heart container are the game's own.
- DOOM is id Software's; the port is of FrenkelS's
  [Doom64KB](https://github.com/FrenkelS/Doom64KB) (GPL), with its game data
  converted from the shareware DOOM1.WAD.
- The wallpaper photos are public domain, as is The Horrible Demon 2 (a
  Game Boy homebrew from 2000, in `release-roms/`).
- Great Borrow Car 6's city, people and vehicles are a bought Game Boy
  Color city tileset. It isn't in this repository: the game is built only
  where the tileset is (`GBC/City`), and the disk images built from it
  include it.

## Notes

Developed using Claude.

## License

Our own code is under the GNU General Public License, version 2: see
[LICENSE](LICENSE). The kernel and BusyBox changes are GPL-2.0 as those
projects are. Third-party code keeps its own license.
