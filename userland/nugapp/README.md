# nugapp: the Nugget Linux desktop SDK

Write an app for nugdesk, the Nugget Linux desktop. The same app runs on the
Macintosh Plus and on the Lisa. It opens windows, draws in them with the
desktop's own fonts and fills, and gets the mouse and keys there.

```c
#include "nugapp.h"

int main(void)
{
	struct nug_event e;
	int win;

	if (nug_init() < 0)
		return 1;		/* not started by the desktop */
	win = nug_window(200, 80, 0, "Hello");
	nug_text(win, 10, 10, NUG_SYSTEM, NUG_TEXT_BLACK, "Hello, world", 12);
	while (nug_event(&e, -1) >= 0)
		if (e.type == NUG_CLOSED)
			break;
	return 0;
}
```

Build it in the project's container with `build-app.sh OUT hello.c`. That
compiles the app with the library (`nugapp.c`) and marks it as an app. To
install it, put the result in `/apps`, where it appears in the Apps menu.
Or put it on any disk, and double-click it to start it. On the Lisa, an
app on the ProFile is run from a copy in the RAM disk, and the copy is
deleted when the app quits. For complete examples, see `settings.c` (a
small one), `scribble.c` (a paint program, with menus, dialogs, files
and the clipboard), and the games: `doubles.c` and `landmine.c` (turn by
turn), `solitaire.c` (dragging), `bricks.c` (animation, below),
`facets.c` (short animations between moves) and `lisaquest.c` (pictures
cut out by masks, and only the cells that change drawn again).

## How it works

The desktop starts the app with two pipes, and the app sends it drawing
commands (`nugproto.h`). The desktop keeps each window's picture, draws
the commands into it, and shows what changed. So:

- **Uncovered windows reappear at once.** A window that's uncovered or
  moved is drawn again from its picture, and the app isn't asked.
- **Each update is atomic.** Commands are buffered and sent in a batch when
  you call `nug_show()` or `nug_event()`, and nothing waits for an answer.
  On a 68000, round trips are what's slow. The desktop composes the whole
  batch (clears, text, bitmaps, scrolls) off screen and puts it on the screen
  in one pass, so a white fill never shows alone before what goes on it.
- **Resizing clears the window.** After a resize the window's picture is
  white and you get `NUG_SIZE`. Draw everything again then.

Memory: a window's picture is 1 bit a pixel, which is 7 KB for 300 by 180.
The library has no stdio or malloc, so an app is small: Settings is 13 KB
in all.

## The calls

Right-click menus for apps are in the SDK too: `NUG_CONTEXT` comes with the
window-local `x`, `y` of a right-click (or Ctrl-click); answer it with
`nug_context_clear()`, one `nug_context_item(label, id)` per item (`NULL` or
`"-"` for a separator) and `nug_context_show()`. The chosen item comes back as
`NUG_MENU` with its `id` in `x`. The desktop also has `NUG_MULTI` apps that
can open several windows.

| Call | |
|---|---|
| `nug_init()` | 0, or -1 if the desktop didn't start this program |
| `nug_window(w, h, flags, title)` | a window; returns its number. Flags: `NUG_GROW` (a size box), `NUG_OWN_GROW` (with `NUG_GROW`: you draw the size box; a press in the content's bottom right 16 by 11 resizes, as NugIRC's at the end of its typing line), `NUG_REDRAWS` (see below), `NUG_ASK_CLOSE` (its close box only asks: `NUG_CLOSED` with `x` 1, the window still open; `nug_close` it, or not), `NUG_DIRECT` (with `NUG_REDRAWS`: drawn on the screen itself when it can be, see Animation), `NUG_MULTI` (opt in to allowing more than one instance of the app; by default opening it again raises the running one) |
| `nug_title(win, title)`, `nug_close(win)` | |
| `nug_min_size(win, w, h)` | the smallest a `NUG_GROW` window may be resized to |
| `nug_beep()` | the alert sound chosen in Settings (the Plus's speaker, with the networking kernel) |
| `nug_tone(hz, ms)`, `nug_glide(hz, hz2, ms)` | a note, or one gliding from one pitch to another; queued, played while the app goes on |
| `nug_play(tune)` | a tune: `"T140 V6 C5/8 E5/8 G5/4. R/8"` -- T tempo, V loudness 1-9, notes A-G (# or b), octave 0-8, /length, `.` dotted, R a rest; each note plucked (it fades) |
| `nug_notes(n, count)`, `nug_sound_stop()` | notes of your own (`struct nug_note`: from, to, ms, loudness, `NUG_FADE`); everything queued stopped |
| `nug_fill(win, x0, y0, x1, y1, pat)` | `NUG_WHITE`, `NUG_BLACK`, `NUG_GRAY`, `NUG_INVERT`, `NUG_DIM` (every other pixel made white: something disabled); x1, y1 just past the edge |
| `nug_frame(win, x0, y0, x1, y1)` | a black outline (one command) |
| `nug_fill_pat(win, x0, y0, x1, y1, pat)` | filled with a pattern of your own: 8 rows, the top bit leftmost, its corner at x0, y0 -- the desktop's own quick fill, where a bitmap of it is drawn a pixel at a time |
| `nug_clip(win, x0, y0, x1, y1)`, `nug_clip_off()` (`nug_update_begin`, `nug_update_end`) | draw only inside the box: every command is clipped to it (on the desktop too), and the desktop only recomposes/redraws that part of the screen. For an expose, clip to it and draw it all; for a text field, status line or scrollbar, clip to just that box |
| `nug_launch(name)` | another app opened (the Lisa: the ProFile's Applications folder, by name) |
| `nug_text(win, x, y, font, color, s, n)` | `NUG_SYSTEM` (Chicago on the Plus, 6x11 on the Lisa), or `NUG_MONO` (6x13); see below |
| `nug_text_w(font, s, n)`, `nug_font_h(font)`, `nug_font_ascent(font)` | measuring, done locally (the widths come with the desktop's hello) |
| `nug_bits(win, x, y, w, h, bits, how)` | a bitmap, rows of (w + 15) / 16 16-bit words, 1 = black; `NUG_COPY`, `NUG_OR`, `NUG_CLEAR`, `NUG_XOR` |
| `nug_bits_stride(win, x, y, w, h, bits, stride, how)` | as `nug_bits`, its rows `stride` words apart: a part of a bigger picture, sent without copying it out first |
| `nug_scroll(win, x0, y0, x1, y1, dx, dy)` | moves part of the window; dx a multiple of 8 |
| `nug_show()` | ends the update: sends what's drawn so far; the desktop shows all of it in one pass |
| `nug_sync()` | `NUG_DONE` with `x` 2 comes when what you've drawn is on the screen: for animation (below) |
| `nug_direct(win)` | 1 while a `NUG_DIRECT` window draws on the screen itself |
| `nug_event(&e, timeout_ms)` | 1 for an event, 0 on timeout, -1 if the desktop has gone (quit) |
| `nug_fd()` | for `select()`, with your own files or sockets |
| `nug_desk_pattern(pat, save)` | the desktop's pattern: 8 rows, the top bit leftmost; `save` 1 keeps it on a disk too (the Lisa's ProFile: the desktop starts with it), and `NUG_DONE` says whether it was. `nug_desk_pat` is the pattern as it is |
| `nug_disk(req, k, ctx)` | a request for the desktop's disk helper (the Lisa's ProFile: `pfs -s`'s requests, fields by tabs, as `"l\t@0ProFile:"` or `"c\t@0ProFile:Notes\t/tmp/x"`); `k(line, ctx)` gets each line of the answer. It waits for the last one, and other events meanwhile are kept for `nug_event` |
| `nug_screen_w`, `nug_screen_h` | 512 by 342 on the Plus, 720 by 364 on the Lisa |

Text colors: `NUG_TEXT_BLACK` and `NUG_TEXT_WHITE` draw the glyphs only.
The fixed font can also paint whole cells: `NUG_CELLS` (black on white)
and `NUG_CELLS_INVERSE` (white on black).

Events, in `struct nug_event`:

| Event | Fields |
|---|---|
| `NUG_DOWN` | `x`, `y`, `clicks` (2 for a double click) |
| `NUG_DRAG` | `x`, `y`: moved with the button held |
| `NUG_UP` | `x`, `y` |
| `NUG_KEY` | `key[0..n-1]`: arrows come as ESC [ A..D, as in a terminal |
| `NUG_SIZE` | `x` by `y`: the new size |
| `NUG_CLOSED` | its close box was clicked, and the window is gone (`NUG_ASK_CLOSE`: `x` 1, asked, still open) |
| `NUG_DONE` | `x`: how a request went (`nug_desk_pattern`'s save: 1 saved; `nug_sync`'s: 2) |
| `NUG_EXPOSE` | (`NUG_REDRAWS` windows) draw `x`, `y` to `x1`, `y1` again |

Coordinates are the window's own, with 0, 0 at the content's top left.
`win` says which window an event is for. An app may have up to 4 windows,
and up to 3 apps can run at a time.

## Windows without a picture

Don't draw a `NUG_REDRAWS` window as soon as it's opened: the desktop sends
an expose for it when it's first on the screen, and anything drawn before
is drawn again. Draw on each expose, clipped to it (`nug_clip`): queued
exposes for a window come as one.


A window's picture costs the desktop 1 bit a pixel: 16 KB for a large
window, on a machine with ~100 KB free. With `NUG_REDRAWS` the desktop
keeps none when RAM is tight: your drawing goes straight to the screen
(into the parts of the window that show), and when part of it is uncovered
you get `NUG_EXPOSE` for it, and draw it again. Draw from your own state,
as a Nano-X or X program does.

On a machine with RAM to spare (the Radius, 1.5 MB free) the desktop keeps
a shadow picture for `NUG_REDRAWS` windows anyway. You draw the same way
(still get the first `NUG_EXPOSE`, and draw again on `NUG_SIZE`), but
uncovering is instant and the desktop can compose each update before
showing it.

## Changes without flashing

Nothing should flash white as it changes (a field typed in, a display, a
count, a scrolled page). Three rules:

- Draw a change as one batch: the clear and what goes on it together,
  with no `nug_event` or `nug_sync` between, then `nug_show()`. The desktop
  composes the whole batch off screen and puts it on the screen in one
  pass, whatever its size or commands (fills, text, bitmaps and scrolls
  together), so the clear never shows alone.
- Wrap a small changing area in `nug_clip(win, x0, y0, x1, y1)` /
  `nug_clip_off()`. The desktop then clips every command to that box
  and only recomposes/redraws that part of the screen. This is how a text
  field updates as you type, or a scrollbar or its thumb is redrawn:

  ```c
  nug_update_begin(win, x, y, x + w, y + h);
  nug_fill(win, x, y, x + w, y + h, NUG_WHITE);
  nug_text(win, x + 2, y + 2, NUG_SYSTEM, NUG_TEXT_BLACK, text, n);
  nug_update_end();
  nug_show();
  ```

- Redraw only what changed: keep what you last drew (a field's text) and
  clear and draw just the characters that differ, and the caret
  (FrogSurf's `cells_update`), not the whole field or line. For scrolling,
  `nug_scroll()` moves existing pixels and you only draw the newly
  exposed strip; and clip a scrollbar to its old and new thumb rectangles
  instead of redrawing the whole bar.

On a machine with little RAM (the Plus, the Lisa: no shadow picture for
`NUG_REDRAWS` windows) the same rules still work: the old small-batch band
and `nug_clip` keep typing and small boxes from flashing without the extra
picture memory.

## Animation

The fastest way: open the window with `NUG_REDRAWS | NUG_DIRECT`. On the
Lisa, while the window is in front with nothing over it, the desktop
leases it to you. The SDK then maps the screen (`/dev/fb0`) and draws your
fills, patterns, frames and bitmaps straight into it, with no round trip.
Text still goes through the desktop (it has the fonts). When anything is
to be drawn over the window (a menu, an alert, another window coming to
the front, a drag), the desktop takes the lease back first. The SDK
answers at once, from inside `nug_event`, and your drawing goes through
the desktop again. Over a leased window the SDK draws the pointer itself
(the desktop sends it the pointer's moves, and draws the part of it
outside the window): it takes it off before drawing where it is, and puts
it back as `nug_event` waits. `NUG_NOPOINTER` asks for none at all over
the window (a game played with the mouse, as Bricks). `nug_direct(win)`
says which way it is now. `bricks.c` gets about 18 frames
a second this way. On the Plus (whose pointer the kernel draws) the lease
isn't given yet, and drawing goes through the desktop as always.

Otherwise, draw a frame, call `nug_sync()`, and draw the next one only
when its `NUG_DONE` (`x` 2) comes. Wait for it in `nug_event`, asleep, and
move your game by the clock, not by frames.

If you draw faster than the desktop can, the frames queue up in the
pipe. The screen falls seconds behind, and so do the mouse and keys,
which the desktop has to pass on to you. Waking every few milliseconds
to check takes the desktop's processor time as well. `bricks.c` does it
this way, and draws only what changed in each frame (the ball, the
paddle, a brick). That gets about 9 frames a second on the Lisa in MAME.
Before, it reported 25 frames a second, but only 1 a second reached the
screen. Text is the desktop's slowest drawing, so redraw it rarely.

`nug_event` with no timeout waits in a plain `read()`, and with one in
`poll()`. On the Lisa a round trip between two processes is 42 ms
through `select()`, 37 through `poll()` and 33 through `read()` alone
(`lisa/test/rtt.sh`).

## Sound

One voice, a square wave, through the Plus's sound buffer: the kernel's
`/dev/sound` (`sound.c`) keeps a queue of notes and fills the buffer at
each vertical blank while one plays (some 2 ms a frame; nothing when it's
quiet). The volume, and the alert sound `nug_beep` plays, are the Settings
panel's. On the Lisa, and with the single disk's kernel, the calls do
nothing. Keep effects short and on events, not each frame: a pluck
(`NUG_FADE`) sounds far gentler than a held square wave. The games show
how: a blip on a hit, a rising arpeggio for a win, a soft falling glide
for a loss.

## The mouse and the keys held

- `NUG_MOVES` (a window's flag): `NUG_MOVE` events as the pointer moves
  with the button up, while the window's in front. A run of moves (or
  drags) already waiting comes as the last one: a game that draws a frame
  between events doesn't play out every step of the mouse's.
- `nug_mods()`: the keys held that change others, as the console says:
  `NUG_MOD_SHIFT`, `NUG_MOD_CMD`, and the Lisa's two Options apart
  (`NUG_MOD_LOPTION`, `NUG_MOD_ROPTION`). Bricks moves its paddle with
  them, held.
- `nug_capture(win, 1)`: the mouse read by the app itself while a game
  is in play (a `NUG_DIRECT | NUG_NOPOINTER` window, in front, the pointer
  over it), not through the desktop: the same `NUG_MOVE`/`NUG_DRAG`,
  `NUG_DOWN` and `NUG_UP` come, kept inside the window, without the
  desktop woken for each of the mouse's reports. `nug_capture(win, 0)`
  gives it back, the pointer where the game left it; the desktop takes it
  back itself when the window isn't in front or leased any more
  (`nug_captured(win)` says; ask again later). Bricks: 28-32 frames a
  second with the mouse moving, 8-13 through the desktop (MAME, the real
  mouse driven). Refused on the Plus.
- `nug_room()`: short of memory, ask the desktop to let go of what it
  can (its kept copies of apps in the RAM disk, those running too: they're
  loaded), then try again. Scribble does, for a bigger canvas.

## More in the SDK

- `nugmodem.h` (`nugmodem.c`): TCP through a Hayes WiFi modem on a serial
  port, for the Lisa, which has no network stack: open, dial host:port,
  read (the modem's NO CARRIER taken out), hang up.
- `nugnx.h` (`nugnx.c`, `nx/nano-X.h`): the part of Nano-X that FrogSurf
  uses, on the SDK, for porting a Nano-X program (`-I nugapp/nx`).
- `nugstdio.h` (`nugstdio.c`): printf for the usual formats and files on
  fds, without the C library's stdio (~15 KB less): build with
  `-include nugstdio.h`.

## The games on the Lisa's ProFile

In the Games folder: `doubles.c` (the Plus's built-in Doubles: on the Lisa
it's an app, so it costs nothing until opened), `landmine.c` (Microwindows'
Landmine, its rules made again in black and white), `solitaire.c`
(Klondike, dealt one at a time, the suits drawn from their shapes at the
start, so they're right on the Lisa's tall pixels too), `bricks.c` (a
ball, a paddle and a wall: the paddle follows the mouse, or the arrows,
or the two Options held; A plays itself, F shows the frame rate) and
`facets.c` (match three: swap two gems side by side to line up three or
more; seven gems told apart by shape and fill; H a hint, A plays itself).
And `lisaquest.c`, a dungeon crawl: ten levels of rooms and corridors, the
Golden Twiggy on the tenth with a dragon keeping it; nine kinds of monster,
drawn as 16 x 16 pictures (16 x 11 on the Lisa); arrows, WASD, hjkl or
the number keys; X explores by itself. What you find goes in a pack of 12:
five weapons, four armors, shields, helms, three rings, four potions and
four scrolls, worn and used from the Inventory (I), with the Character (C)
showing level, experience, health, attack, defense and gear: modal dialogs
over the map, from its Hero menu too -- an example of an app's own menus
and dialogs. Solitaire, as a card's dragged over where it may go, lights
that up (inverted). And `bubbles.c`, a bubble shooter: aim with the mouse
(or the arrows), shoot up into the bubbles hanging from the ceiling; three
of a kind joined pop, what's left hanging falls; a new row every few
shots, the game over past the dotted line. Its field is made in memory and
copied to the window at once (a game drawing more than a few things a
frame: no flicker).

## The apps on the Lisa's ProFile

`calculator.c`, `wallpaper.c`, `settings.c` (it sets the Lisa's clock
through `/proc/lisa_rtc`) and NugEdit, all as the Plus's desktop has them
built in. NugEdit is nugdesk.c's own editor, made an app at build time by
`mknugedit.py` on `nugedit-shim.h`, which stands in for the parts of
nugdesk it uses (its windows, its menus, now the menu bar's, and the disk
helper through `nug_disk`) -- an example of moving a larger program onto
the SDK without rewriting it.

## The menu bar

While an app's window is in front, the menu bar is the app's, as on the
Mac: the triangle menu, then the application menu, the app's name in bold,
then the app's File and Edit and any menus it adds. The application menu
is the desktop's: About NAME... (the SDK's box, `nug_about`), Minimize
(Command-M: its window in front, to a tile) and Quit NAME (Command-Q: all
the app's windows, as their close boxes; an app with none is sent
SIGTERM). With the desktop in front the bar is the desktop's own (Apps,
Disk, Edit, View); with a NugTerm, NugTerm's.

Every app has, without asking:
- File: Close (Command-W: its window in front, as the close box).
- Edit: Undo, Cut, Copy, Paste and Clear, gray until it turns them on.

The calls (`nugapp.h` says more):
- `nug_item(menu, label, id, key)`: an item in `NUG_FILE` (above Close),
  `NUG_EDIT` (below the standard ones) or a menu of the app's own
  (`nug_menu(title)`, after Edit). Chosen, it comes as `NUG_MENU`, its id
  (1 to 0x7fef) in `e.x`. `key` a letter, `'N'` for Command-N: that key
  then chooses it, rather than coming as a key. A label `"-"` is a line.
- `nug_item_enable(id, on)`, `nug_item_check(id, on)`: gray or not, a
  check by it or not. The standard Edit items (`NUG_MUNDO`, `NUG_MCUT`,
  `NUG_MCOPY`, `NUG_MPASTE`, `NUG_MCLEAR`) come as `NUG_MENU` once turned
  on. To lay out Edit differently, `nug_item` them in with their ids: the
  first one takes the SDK's own Edit items out (NugEdit does).
- `nug_menu_clear(menu)`: one of the app's own menus emptied, to fill
  again with `nug_item`: a list that changes (NugIRC's channels open).
- `nug_item_keys(menu, label, key, sends)`: an item that, chosen, comes as
  keys typed (`NUG_KEY`): for an app that already does it with a key. The
  games' New Game is `nug_item_keys(NUG_FILE, "New Game", 'N', "N")`.

- `nug_help(name, text)`: a Help menu, always the bar's last, with
  "NAME Help...": chosen, the SDK opens a window of its own, "NAME Help",
  with the text (lines split at `\n`, the first a bold heading, an empty
  line half a line) and an OK button, and closes it on OK, Return, Escape
  or its close box -- its events never reach the app. The app gets
  `NUG_MENU` with `NUG_MHELP` as it opens (Bricks pauses). Every game has
  one: what it's about and its keys.

- `nug_about(text)`: the About box's text (its first line, the name, a
  bold heading); without it: the name, and "An app for Nugget Linux".
  Every app has one.

The menus go to the desktop as they change, at the next `nug_event`: an
app can set what's gray just before it waits (Scribble's `menus_now`), and
only what changed is sent. The desktop draws and tracks the menus itself,
so a menu opened costs the app nothing until an item is chosen.

## Text, and drawing on the screen itself

Leased (`NUG_DIRECT`), fills and bitmaps reach the screen at once, but
text and scrolls go through the desktop and land a moment later. The SDK
notes what it has sent and not yet seen drawn; a direct fill or bitmap
over any of it waits for the desktop first (a round trip, only then): a
button's label changed quickly, the old one no longer lands on the new.

## A compiler bug, fixed

With `-msep-data` gcc 16.2 took a word or a byte from a GOT slot
(`subw %a5@(148)`: the pointer's high half, on the 68000) when it narrowed
a pointer to a short or stored it a byte at a time: LisaQuest's cell
numbers came out wrong, and BusyBox grep's "(standard input)" a null
pointer. The toolchain is now built with a patch for it
(`docker/patches/gcc/16.2.0/0002-m68k-read-a-got-slot-whole.patch`), and
`build-app.sh` still looks for it in what it builds, and refuses the
program.

## Not yet

A clipboard of the desktop's own (apps share `/tmp/.clipboard`).
