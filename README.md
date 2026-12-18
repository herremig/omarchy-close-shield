# Close Shield

An Omarchy shell plugin that asks before Super + W or Super + Q closes a
window, so a stray key press doesn't lose your work.

![The Close Shield card for a Ghostty window running nvim](docs/card.png)

## How it works

- Super + W or Super + Q opens a **Close window?** card for the focused
  window, with **Keep open** selected.
- Press the same key again, or pick **Close**, to close the window.
- Esc, Enter (on Keep open) or a click outside keeps it. Anything else you type
  while the card is up is swallowed rather than sent to a window.
- The card shows the app's icon and name, the window's title and the keys you
  can press.

### What else would close

The card says what goes with the window:

- **Terminals:** the programs running in it, such as **Also stops: nvim**. Its
  shells aren't listed; programs inside tmux or zellij aren't either, because
  their sessions keep running.
- **Apps that run all their windows from one process,** such as Chrome: how
  many of its other windows stay open.

### Apps that close without asking

Press **A** on the card, or pick **Close, and don't ask again for &lt;app&gt;**,
to close the window and stop that app asking. Its windows then close at once on
Super + W or Super + Q.

The list is kept in
`~/.local/state/omarchy/close-shield/skipped-apps.json`, one window class per
entry.

### The shield on the bar

Click the shield to see which apps close without asking, with **Ask again** to
put one back. The shield has a check mark while any app is on the list.

![The shield on the bar, with its list of apps that close without asking](docs/shield-popup.png)

`omarchy-shell close-shield toggle` (or `open`, `close`) shows the list from a
key binding.

### Several monitors

The card opens on the window's monitor. If focus is on another monitor, it
moves to the window's monitor first.

## Requirements

Omarchy with shell plugin support (Quickshell) on Hyprland. The plugin runs
`hyprctl clients -j` and `ps` to work out what else would close, and `mkdir`,
`mktemp` and `mv` to save the list of apps; all ship with Omarchy. It makes no
network requests and writes only its own list in
`~/.local/state/omarchy/close-shield/`. It doesn't change your key bindings:
you add the two lines below yourself.

## Install

```sh
omarchy plugin add https://github.com/herremig/omarchy-close-shield.git --enable
```

Then send Super + W and Super + Q to it, in `~/.config/hypr/bindings.lua`:

```lua
o.rebind("SUPER + W", "Close window", "omarchy-shell shell summon herremig.close-shield '{\"key\":\"W\"}'")
o.rebind("SUPER + Q", "Close window", "omarchy-shell shell summon herremig.close-shield '{\"key\":\"Q\"}'")
```

and put the shield on the bar:

```sh
omarchy bar put herremig.close-shield --section right
```

## Remove

Delete the two `o.rebind` lines from `~/.config/hypr/bindings.lua` (Super + W
and Super + Q go back to closing windows at once), then:

```sh
omarchy plugin remove herremig.close-shield
rm -rf ~/.local/state/omarchy/close-shield
```

## Tests

```sh
node tests/model.test.mjs
```
