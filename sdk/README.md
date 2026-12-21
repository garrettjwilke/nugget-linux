# Writing software for Nugget Linux

Nugget Linux runs a small desktop, `nugdesk`, on a 4 MB Macintosh Plus
(and on a Lisa 2/10). This guide is for C programmers who want to write
apps and games for it. You'll build on a modern computer with a cross
compiler, put the result on a floppy image, and run it on a real Plus or
in an emulator.

You can make two kinds of program:

- **Desktop apps.** Windows, menus, text, bitmaps, the mouse and the
  keyboard, all through the desktop. The same program runs on the Plus and
  on the Lisa. Examples: Calculator, Scribble, NugEdit, Solitaire.
- **Full-screen games.** The desktop lends you the whole screen, and you
  draw straight into video memory, with page flipping and the keyboard read
  directly. This is how the fast games work (Super Action Guy, Great Borrow
  Car 6, Time Guy 3D, Legend of Moof). They run on the Plus only.

The rest of this folder:

| | |
|---|---|
| `build.sh` | Builds an app from your C and assembly files |
| `mkdisk.py` | Puts your apps on an 800K Mac floppy image |
| `make-sdk-image.sh`, `Dockerfile` | Packages the toolchain as one Docker image (for sharing) |
| `template/hello.c` | A desktop app to start from |
| `template/game.c` | A full-screen game to start from |

The API reference is [userland/nugapp/README.md](../userland/nugapp/README.md),
and the header is [nugapp.h](../userland/nugapp/nugapp.h). This guide is
the part that comes before and around it.

## 1. Setting up

You need Docker, Python 3, and this repository.

**The toolchain** (gcc for the 68000, building flat binaries for uClinux,
and the C library apps link with) comes one of two ways:

- **The SDK image.** If someone gives you `nugget-sdk.tar.gz`, load it:

  ```sh
  docker load -i nugget-sdk.tar.gz
  ```

  That's all: about 90 MB to download, 355 MB loaded.
- **Build it yourself.** Follow "Building" in the [main README](../README.md):
  build the `macplus-build` image and the toolchain (this takes a few
  hours), then run `./make-floppy.sh` once, which builds the C library.
  `sdk/build.sh` uses this setup when there's no `nugget-sdk` image. To
  make an SDK image for others from it, run
  `sdk/make-sdk-image.sh -o nugget-sdk.tar.gz`.

**For disk images**, Python's `machfs`:

```sh
python3 -m venv .venv && .venv/bin/pip install machfs
```

**Something to run Nugget on**, with the Nugget release disks (`dist/`,
or a release download):

- A Macintosh Plus with a Floppy Emu (or real floppies). The 5 MB hard disk
  image, `nugget-68k-hd.dsk` in the Floppy Emu's HD20 mode, is the
  easiest: everything on one disk, and room for your apps.
- [Snow](https://snowemu.com), an emulator that runs the floppies and the
  SCSI disk image (`nugget-68k-hd.hda`), and lets you insert your app's
  floppy in a second drive.
- MAME (`macplus`), for scripted tests and profiling (see section 7).

## 2. Your first app

From the repository's top folder:

```sh
sdk/build.sh Hello sdk/template/hello.c
.venv/bin/python sdk/mkdisk.py hello.dsk --name "Hello" Hello
```

That makes `Hello` (a 16 KB program) and `hello.dsk` (and `hello.image`,
the same disk in DiskCopy 4.2 form). Boot Nugget, insert the disk (the
Floppy Emu, or your emulator's second drive), and its icon appears on the
desktop. Double-click it, open its Applications folder, and double-click
Hello. Click in its window, or press Space, to count. It has its own menu
(Counter), plus About and Help.

To keep an app, drag it from your floppy into Nugget HD's Applications
or Games folder. The desktop lists those folders' apps in its Apps menu
when it starts.

`build.sh` options:

```sh
sdk/build.sh [-s STACK] [-I DIR] [-D NAME[=VALUE]] OUT SOURCE...
```

Sources can be C (`.c`) and 68000 assembly (`.S`), and must be under the
folder you run it from. `-s` sets the stack (4096 bytes by default; give
recursive code, or big local arrays, 8192). `mkdisk.py --games` puts the
apps in a Games folder instead of Applications.

### App icons

Icons are not stored inside app binaries. They are 32x32 1-bit
black-and-white pictures compiled into `nugdesk` (`desktop/mkwmicons.py`
writes `desktop/microwindows/src/nanox/wmicons.h`), matched to an app by its
filename (case, spaces and hyphens don't matter). To give an app an icon:

1. Save a PNG or BMP as `nugget-linux/icons/<name>-tile.png` (or `.bmp`).
   32x32 is ideal; larger images are fitted to 32x32, and anything darker
   than mid-gray becomes black while white or transparent becomes white.
2. From `nugget-linux/`, run `python3 desktop/mkwmicons.py`.
3. Rebuild the desktop and disk image (`RADIUS=1 ./make-floppy.sh hd` for
   the Radius hard disk; `./make-floppy.sh hd` for the standard one), then
   rebuild/reinstall any custom apps whose binaries live on that disk.

Every `<name>-tile.png`/`.bmp` is picked up automatically and mapped to the
app named `<name>`. Placeholders for the current custom apps are
`icons/nugbook-tile.png`, `icons/nugsurf-tile.png` and
`icons/nugwiki-tile.png`: edit those in any image editor, then repeat steps
2 and 3. Rebuilding just an app (`make` in its folder) does not rebuild
`nugdesk`, so its icon won't change until the desktop is rebuilt.

## 3. How a desktop app works

An app is a separate process. The desktop starts it with two pipes, and
the SDK (`nugapp.c`, linked into your program) sends it drawing commands
and reads events back. That shapes everything:

- **Drawing is batched.** Calls like `nug_fill` and `nug_text` are queued,
  and sent when you call `nug_show()` or wait in `nug_event()`. Nothing waits
  for an answer: on a 68000, a round trip between two processes costs about
  20 ms, so the API avoids them.
- **The desktop keeps your window's picture.** When your window is
  uncovered or moved, the desktop redraws it without asking you. (A big
  window's picture costs the desktop memory. With `NUG_REDRAWS`, the desktop
  keeps no picture and sends you `NUG_EXPOSE` events instead.)
- **Events come from `nug_event(&e, timeout_ms)`.** It returns 1 for an
  event, 0 on timeout, and -1 when the desktop has gone (then quit). The
  main loop is `while (nug_event(&e, -1) > 0) { switch (e.type) ... }`.
- **Close means quit.** `NUG_CLOSED` comes for your window's close box,
  Command-W, and the application menu's Quit. Return from `main` then.
- **Menus are yours to add.** Every app gets File (with Close) and Edit
  (Undo, Cut, Copy, Paste, Clear, grayed until you enable them). Add your
  own with `nug_menu` and `nug_item`; a chosen item comes back as
  `NUG_MENU` with your id. `nug_about` and `nug_help` give you an About box
  and a Help window with no further code.

Read [hello.c](template/hello.c) alongside this. Its whole structure is:
`nug_init`, the menus and About/Help, `nug_window`, draw everything once,
then the event loop.

### The house rules

Nugget apps look and behave alike. Please follow these:

- **Never flash.** Redraw only what changed, and draw a change as one
  batch: the white fill and the new text together, with no `nug_event`
  between. The desktop composes each batch off screen and puts it on the
  screen in one go, so nobody ever sees the white. (`draw_count` in
  hello.c does exactly this.) For a box that changes on its own (a text
  field, a status line, a scrollbar thumb), wrap the redraw in
  `nug_clip(win, x0, y0, x1, y1)` / `nug_clip_off()`: the desktop then
  clips every command to that box and only redraws that part of the screen.
- **Stay small.** The library has no stdio and no `malloc`, and Hello is
  16 KB. Memory is tight: see the next section.
- **Mac-like.** Menus in the menu bar, Command-keys for menu items, About
  and Help filled in, a close box that quits.

## 4. Memory, and the 68000

The Plus has 4 MB, and much of it is the kernel, the root file system and
the desktop. With the desktop running, a few hundred KB are free; on the
Lisa (2 MB), about 120 KB. Some things to know:

- **There's no MMU.** Every program shares one address space, and a stray
  pointer can crash the machine, not just your app. Test carefully.
- **A program needs one contiguous block** for its data, bss and stack,
  rounded up to a power of two. Keep data + bss + stack under 32 KB and
  you need only a 32 KB block. At 33 KB you need 64 KB, which may not be
  free once memory is fragmented. Put big buffers on the heap (`malloc`
  from the C library), allocated at start-up, not in static arrays.
  (Exceptions exist: the games do keep large static buffers, but they
  need the screen to themselves anyway.)
- **The code runs from where it's loaded.** It doesn't count against that
  block.

### Writing fast code

The 68000 runs at 7.8 MHz, has no cache, and shares its memory bus with
the video, which steals cycles. Things that are free on a modern machine
aren't here:

| Costly | Do this instead |
|---|---|
| 32-bit multiply (a library call, 100+ cycles) | 16 × 16 → 32: cast both sides to `short`, or use `muls.w` in an inline (see below) |
| Any division or `%` (a library call, several hundred cycles) | Shifts, masks (`& (N-1)` for powers of two), or a table; divide once, outside the loop |
| Shifts by a variable or large amount (2 cycles a bit) | Byte moves, `swap`, pre-shifted copies of sprites |
| A system call (about 1 ms) | Batch: one `read` of many events, not many reads |
| A round trip to the desktop (about 20 ms) | Don't wait for answers; the SDK avoids them |
| Sleeping (a trip through the scheduler: tens of thousands of cycles) | In a game, poll the blank counter (section 5) |
| Redrawing everything | Dirty rectangles: redraw only what moved |

gcc sometimes calls the library multiply even for 16-bit operands. The
games force the right instruction with this:

```c
static inline __attribute__((always_inline)) long m16(short a, short b)
{
	long r = a;

	__asm__("muls.w %1,%0" : "+d" (r) : "dmi" (b));
	return r;
}
```

### Assembly

When a loop really matters (copying the screen, drawing sprites, writing
sound samples), write it in 68000 assembly, in a `.S` file passed to
`build.sh` like a C file. The calling convention is gcc's:

- Arguments are on the stack, as 32-bit longs: the first at `4(%sp)` on
  entry.
- The result goes in `%d0`.
- `%d0`, `%d1`, `%a0` and `%a1` are yours to use. Save and restore any
  other register you change (`movem.l %d2-%d7/%a2-%a4,-(%sp)`).
- **Never touch `%a5`.** Programs are built with `-msep-data`: `%a5` points
  at your program's data (its GOT), and everything breaks if it changes.

Good examples in [userland/nugapp/](../userland/nugapp/): `agcopy.S`
(copying the screen with `movem`), `gbcview.S` (a copy through a jump
table) and `moofblit.S` (sprites through masks).

## 5. Full-screen games

A full-screen game asks the desktop for the screen, then draws straight
into video memory. Read [game.c](template/game.c): it's a complete,
working game in about 300 lines, and every technique below is in it.

**Getting the screen.** Open a small window first (without one, the
desktop's "Opening..." box stays up and steals CPU), then call
`nug_fullscreen(1)`. When you're done, call `nug_fullscreen(0)`. The desktop
puts its picture back, and does so too if your game crashes.

**Two pages.** The Plus has two screen buffers. You draw into the one not
shown, then show it from the next vertical blank, so the player never sees
a half-drawn frame. The kernel's framebuffer driver (`/dev/fb0`) does this
with `ioctl`s:

| ioctl | |
|---|---|
| `FBIOGET_FSCREENINFO` | `smem_start` is page 0's address (no MMU: use it as a pointer) |
| `MACPLUSFB_ALT` (`_IOR('F', 0x92, unsigned long)`) | page 1's address |
| `MACPLUSFB_PAGE` (`_IOW('F', 0x90, int)`) | show page 0 or 1 from the next blank; returns the blank count now |
| `MACPLUSFB_VBLS` (`_IOR('F', 0x91, unsigned long)`) | the blanks so far (60.15 a second) |
| `MACPLUSFB_WAITVBL` (`_IOW('F', 0x93, unsigned long)`) | sleep until a blank after the count given |
| `MACPLUSFB_VBLADDR` (`_IOR('F', 0x95, unsigned long)`) | the blank counter's own address |

A page is 512 × 342 pixels, 64 bytes a row, a bit a pixel, 1 is black.

**Waiting for the blank.** After a flip, the page that was showing stays
on screen until the next blank, so you mustn't draw on it before then.
Don't sleep for it with `MACPLUSFB_WAITVBL`: get the counter's address with
`MACPLUSFB_VBLADDR` once, and loop until the count changes. That's no
system call and no trip through the scheduler. (On Super Action Guy, this
alone took scrolling from about 18 fps to 24.) Better still, do useful work
while you wait.

**Drawing only what changed.** The page you're drawing on shows the frame
before last, not the last one. So keep, for each page, what you drew on
it: next time, erase that and draw the new positions. `game.c` keeps a
`struct was` for each page.

**Timing.** Run the game's logic in fixed steps (a step per blank in
`game.c`; 20 ms steps in the bigger games), as many as time has passed,
whatever the frame rate. Then the game runs at the same speed when the
frame rate drops. The bigger games also draw each moving thing between its
last two positions, at the moment the frame will be shown, which looks
smooth even at 15 fps.

**The keyboard.** Read `/dev/input/event0` yourself, and `EVIOCGRAB` it,
so that keys go to the game and not to the desktop. You get presses and
releases, so you know which keys are held. Release the grab when you quit.
Still call `nug_event(&e, 0)` now and then, to see `NUG_CLOSED` if the
player quits from the desktop.

**Game mode.** While a game has the screen, the kernel's timer tick runs
half as often, which gives the game about 5% more of the CPU. This happens
automatically inside `nug_fullscreen`.

**Bigger worlds.** For scrolling, keep the level's picture in a ring
buffer a little bigger than the screen, add columns as they come into
view, and copy the view from it each frame. To scroll smoothly in steps
smaller than 8 pixels, keep copies shifted by 4 pixels as well (byte
copies are much faster than shifting). Super Action Guy (`actionguy.c`,
`agcopy.S`) and Great Borrow Car 6 (`gbcity.c`, `gbcview.S`) both work this
way.

## 6. Sound

`nug_tone`, `nug_glide`, `nug_play` (a tune: `"T140 V6 C5/8 E5/8 G5/4"`)
and `nug_notes` queue notes; nothing waits. The Plus has no sound chip:
the kernel rewrites the sound buffer 60 times a second while a note plays,
which costs about 9 to 13% of the CPU (more for high notes). In a game,
keep sounds short: a 75 ms blip, not a 400 ms jingle. There's no sound on
the Lisa or on the single-floppy system.

## 7. Testing and debugging

- **On the real machine** with the Floppy Emu, rebuild, rewrite the
  floppy image, and swap disks. That loop takes about a minute.
- **In Snow**, insert your floppy image in a drive. This is the
  easiest way to try things.
- **Printing.** Your app has no terminal. Write messages to the serial
  port (`/dev/ttyS0`, the modem port) and watch them with a serial cable
  or your emulator's serial output. Or write to a file in `/tmp` and look
  at it in a NugTerm window.
- **Crashes.** With no MMU, a bad pointer may crash the whole machine.
  The kernel prints what it knows to the console and to `dmesg`.
- **MAME** runs Nugget for scripted tests: the [mame/](../mame/) folder
  boots the system, types commands over the serial port, clicks, and
  saves screenshots. It can also sample where the CPU is spending time
  (`mame/pcsamp.lua`): map the addresses to functions with the symbols
  `build.sh` leaves beside your app (`Hello.gdb`: an ELF file, for
  `nm`, from the toolchain).

## 8. The Lisa

Desktop apps run on the Lisa unchanged. Things to allow for:

- The screen is 720 × 364 (`nug_screen_w`, `nug_screen_h`), with tall
  pixels: a circle on the Plus is an oval there.
- The system font is a 6 × 11 bitmap, not Chicago. Measure with
  `nug_text_w`, don't assume widths.
- There's much less free memory: about 120 KB with the desktop running.
- There's no second screen page and no sound. For animation, use a
  `NUG_REDRAWS | NUG_DIRECT` window (see "Animation" in the API reference).
- Apps live on the ProFile hard disk and run from a copy in the RAM disk.

## 9. Sharing what you make

Give people the floppy image (`.dsk` or `.image`): it works with a Floppy
Emu, a real disk, or an emulator. Say which Nugget release you built
against. If your app could be part of Nugget itself, the project's own
apps live in [userland/nugapp/](../userland/nugapp/) and are built into
the disks by `make-floppy.sh`.

## More examples

| File | Shows |
|---|---|
| `userland/nugapp/settings.c` | A small app: lists, buttons, saving settings |
| `userland/nugapp/scribble.c` | Menus, dialogs, files, the clipboard |
| `userland/nugapp/doubles.c`, `landmine.c` | Turn-based games in a window |
| `userland/nugapp/solitaire.c` | Dragging |
| `userland/nugapp/bricks.c` | Animation in a window (`NUG_DIRECT`), on the Plus and the Lisa |
| `userland/nugapp/actionguy.c` | A full-screen platformer: rings, sprites, smooth scrolling |
| `userland/nugapp/gbcity.c` | A full-screen top-down game: traffic, four-way vehicles (its art not in the tree) |
| `userland/nugapp/raycast.c` | A full-screen 3D maze (Time Guy 3D) |
