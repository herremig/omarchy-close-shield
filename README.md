# Close Guard

An Omarchy shell overlay that asks before Super + W closes a window.

- Super + W opens "Close <window>?" with **Keep open** selected.
- Press Super + W again, or pick **Close**, to close the window.
- Esc, Enter (on Keep open), or a click outside keeps it. Anything else you type
  while the question is up is swallowed rather than sent to a window.

Bind it in `~/.config/hypr/bindings.lua`:

```lua
o.rebind("SUPER + W", "Close window", "omarchy-shell shell summon herremig.close-guard '{}'")
```

Tests: `node tests/model.test.mjs`
