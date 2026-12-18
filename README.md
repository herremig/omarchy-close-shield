# Close Shield

An Omarchy shell overlay that asks before Super + W or Super + Q closes a window.

![The Close Shield card asking whether to close a window](docs/screenshot.png)

- Super + W opens a "Close window?" card with **Keep open** selected.
- Super + Q does the same.
- Press Super + W or Super + Q again, or pick **Close**, to close the window.
- Esc, Enter (on Keep open), or a click outside keeps it. Anything else you type
  while the question is up is swallowed rather than sent to a window.

Bind it in `~/.config/hypr/bindings.lua`:

```lua
o.rebind("SUPER + W", "Close window", "omarchy-shell shell summon herremig.close-shield '{\"key\":\"W\"}'")
o.rebind("SUPER + Q", "Close window", "omarchy-shell shell summon herremig.close-shield '{\"key\":\"Q\"}'")
```

Tests: `node tests/model.test.mjs`
