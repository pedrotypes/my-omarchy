# my-omarchy

My [Omarchy](https://github.com/basecamp/omarchy) bar widgets and shell plugins. The layout mirrors `~/.config/omarchy/`, so a file at `plugins/gil.herdr/Panel.qml` here lives at `~/.config/omarchy/plugins/gil.herdr/Panel.qml` on the machine.

Built against Omarchy 4.0.4 (Hyprland 0.56).

## Install

Copy what you want into place, then restart the shell:

```bash
cp -a plugins/<id> ~/.config/omarchy/plugins/
cp -a bar/modules/<name>.qml ~/.config/omarchy/bar/modules/
cp -a bar/scripts/<name> ~/.config/omarchy/bar/scripts/
omarchy restart shell
```

Hot reload doesn't re-instantiate a running widget, so code changes always need `omarchy restart shell`.

## Own widgets

### gil.herdr

herdr agents that need attention (blocked or done) or are working.

![gil.herdr in the bar: blocked, done only, idle](screenshots/herdr-bar.png)

![gil.herdr overlay](screenshots/herdr-overlay.png)

- **Bar widget**: herdr's sidebar dot with the count of agents needing attention plus working ones inside: red if any agent is blocked, else teal if any is done, else yellow if only working, a hollow ring in the bar foreground at 0. The panel lists the agents, blocked then done then working (`j`/`k`, Enter, or click) and jumps to the pane: `herdr agent focus`, then raises the terminal window whose process tree holds the herdr client for that server.
- **Overlay**: the same list centered at the Omarchy menu's size (its `[menu]` surface, row, and font tokens). Up/Down or `j`/`k`, Enter jumps, Esc closes. `omarchy-shell shell toggle gil.herdr` opens it.
- **Service**: `Service.qml` runs a single `herdr-attention watch`; the bar widget and the overlay read from it (`shell.serviceFor("gil.herdr")`).

It covers the local herdr server and every running `herdr --remote <target>` client, each over one long-lived ssh that streams `herdr api snapshot`, so a poll never pays for an ssh handshake. A stream with no snapshot for 10s (counting time suspended) is dropped and reconnected, so a dead connection never leaves stale agents in the bar. `done` follows herdr's client badges, not the API: the API keeps `done` until an explicit `agent focus`, while a herdr client counts every completion that existed when it attached as viewed, and then a completion as viewed once its tab is on screen in the focused terminal window. The watcher applies the same rules per attached client and keeps them in `$XDG_STATE_HOME/gil.herdr/viewed.json`, so the bar matches what the herdr window shows. Colors are herdr's gruvbox palette, hardcoded. Window focus uses the Lua `hl.dsp.focus` dispatch (Hyprland 0.56), falling back to `focuswindow`. It's a plugin rather than a `qml` module so it can use the shared panel; `keepLoaded` keeps the service running.

Setup after copying:

```bash
omarchy plugin enable gil.herdr --section right
```

Optional keybinding, in `~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER + H", "Herdr agents", "omarchy-shell shell toggle gil.herdr")
```

Optional Omarchy menu entry (SUPER+SPACE, search "herdr agents"): a `trigger.herdr-agents` entry in `~/.config/omarchy/extensions/omarchy-menu.jsonc` whose action is `omarchy-shell shell summon gil.herdr '{}'`.

### sysmeter

`bar/modules/sysmeter.qml` and `bar/scripts/sysmeter`: three tiny vertical meters for CPU, GPU and memory (C, G, M). Memory is (MemTotal - MemAvailable) / MemTotal. Add it to a bar section in `~/.config/omarchy/shell.json` as `{ "id": "sysmeter", "type": "qml" }`.

![sysmeter](screenshots/sysmeter.png)

### gil.notification-history

A bell in the bar for notifications you missed. Left-click shows the last ten notifications again, as normal pop-ups (`omarchy-shell notifications showHistory`, the same as SUPER+SHIFT+ALT+comma). Left-click again while they're up hides them all (`dismissAll`); right-click always hides them. Plugins can't see the pop-up stack, so the button counts the history as shown from the click until the replayed pop-ups would have expired (8 s, Omarchy's normal toast duration) or until it dismisses them. The bell is highlighted while they're shown.

Setup after copying, e.g. at the far right:

```bash
omarchy plugin enable gil.notification-history --section right
omarchy bar move gil.notification-history --after omarchy.power
```

### gil.browser-picker

Chooses which installed browser opens a link, instead of always the default.

![gil.browser-picker overlay](screenshots/browser-picker.png)

Every link an app opens through xdg-open or the portal (http and https) lands in an overlay card in the herdr overlay's shape (the Omarchy menu's `[menu]` surface, row, and font tokens): the link under the header, the installed browsers with their icons, `j`/`k` or Up/Down move, Enter opens the link in the browser under the cursor and remembers the choice in `$XDG_STATE_HOME/gil.browser-picker/last` (the cursor starts there next time), Esc or a click outside cancels. The chosen browser launches through Omarchy's own path: `omarchy-cmd-browser-handoff`, else `uwsm-app` via `systemd-run --user`, then `omarchy-hyprland-focus-app`. If the shell does not answer (restart in flight, a TTY), the link opens in the plain default browser with a notification, so no click is lost. A browser entry is a `.desktop` file that registers `x-scheme-handler/http` or `https` and has Categories `WebBrowser`, so scheme-registering apps that are not browsers stay out; entries dedupe by binary (Chrome ships a NoDisplay duplicate; the visible one wins).

The hook is one line: `~/.local/share/applications/omarchy-browser.desktop`, the http/https handler that `hyprland-mimeapps.list` names, runs the plugin's summon script instead of Omarchy's launcher. `omarchy default browser`, `omarchy-launch-browser`, `$BROWSER` and the private-window launch keep acting on the plain default, because `omarchy-cmd-default-browser` skips that entry by name.

Setup after copying:

```bash
omarchy plugin enable gil.browser-picker
omarchy restart shell
sed -i "s|^Exec=.*|Exec=$HOME/.config/omarchy/plugins/gil.browser-picker/browser-picker summon %U|" \
  ~/.local/share/applications/omarchy-browser.desktop
```

Undo by restoring that entry's `Exec=omarchy-launch-browser %U`. Links clicked inside a browser still navigate in that browser; the picker only sees links an app hands to the desktop.

## Cloned plugins

Made with `omarchy plugin clone <id>`, which copies a packaged widget into `~/.config/omarchy/plugins/<user>.<name>/` and points the bar at the copy. A clone no longer gets upstream fixes, so they're merged by hand. The originals are Omarchy's (MIT, Copyright (c) David Heinemeier Hansson / 37signals).

| Clone | Cloned from | Upstream source | Base version | What changed |
| --- | --- | --- | --- | --- |
| `gil.tray` | `omarchy.tray` | `shell/plugins/bar/widgets/Tray.qml`, `TrayModel.js` (unchanged) | 4.0.4-1 | New `maxVisible` setting (default 6, 0 = unlimited): pinned icons, then the rest in tray order, show inline up to that count; only the overflow goes behind the caret, and the caret is hidden when nothing overflows. Middle-click on an icon opens the Pin/Hide popup while the caret is hidden. `moduleName` is `gil.tray`, and `persistTrayState` keeps the entry's other settings (so pin/hide doesn't drop `maxVisible`). |

To use a clone, point the bar entry in `~/.config/omarchy/shell.json` at its id (`gil.tray`) instead of the `omarchy.*` one.

`gil.tray`:

![gil.tray](screenshots/tray.png)

### Merging an Omarchy update

3-way: old upstream = base, new upstream = theirs, clone = ours.

1. Get the base from the package cache: `bsdtar -xOf /var/cache/pacman/pkg/omarchy-<base>-x86_64.pkg.tar.zst usr/share/omarchy/<upstream source>`. If `paccache` removed it, use the `v<base>` tag of https://github.com/basecamp/omarchy (repo path without `usr/share/omarchy/`).
2. `diff -u base new` to see what upstream changed; if nothing, the clone needs nothing.
3. Merge with `git merge-file <clone> <base> <new>`, resolve conflicts, keep the clone's `moduleName` and its own changes.
4. Check the manifest too (`*.manifest.json` vs the clone's `manifest.json`): keep `id`, `name` and `clonedFrom`, take anything else new.
5. `omarchy restart shell`, check the bar, then update the base version in the table above.
