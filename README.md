# DeepSeek Harness desktop app (Linux)

While we wait for the official DeepSeek client, I created this wrapper to let you
launch DeepSeek Harness as a Linux desktop app.

Runs [`@deepseek-ai/dsh web`](https://deepseekdsh.com/tutorials/linux) as a native-looking
Linux app: the launcher boots the local server, captures its tokenized session URL, and
opens the UI in a chromeless app window (Chromium `--app` mode) with its own taskbar
entry and icon.

## Requirements

Before installing this wrapper, make sure you have:

- **DeepSeek Harness** installed by following the
  [official Linux installation guide](https://deepseekdsh.com/tutorials/linux).
- **A Linux desktop environment with Bash**.
- **Node.js and npm**, with `npx` available.
- **A Chromium-based browser**: Google Chrome, Chromium, Brave, or Microsoft Edge.
  The wrapper automatically selects the first supported browser found on your
  `PATH`. You can override this with `DSH_APP_BROWSER`.
- **Standard Linux command-line utilities**, including `setsid` (usually provided
  by `util-linux`), `nohup` (usually provided by `coreutils`), and `curl`.
  The wrapper uses `curl` to check whether an existing server can be reused.

For terminal access, make sure `~/.local/bin` is on your `PATH`.

## Install

```bash
./install.sh              # copies into ~/.local (no root needed)
./install.sh --desktop    # also place a trusted launcher on the Desktop
./install.sh --uninstall  # remove everything again
```

Then find **DeepSeek Harness** in your application menu (KDE/GNOME/etc.), or run
`deepseek-harness-app` from a terminal.

## How it works

1. `deepseek-harness-app` starts the installed `dsh web --no-open` (or
   `npx --prefer-offline @deepseek-ai/dsh@latest web --no-open` if `dsh` is not
   installed) on a fixed port (`127.0.0.1:8787` by default) in its own process
   group.
2. The server prints a session URL containing a `?token=…` auth token; the launcher
   captures it into `~/.local/state/deepseek-harness/url` (mode 600).
3. It opens `google-chrome --app=<url>` with a dedicated browser profile
   (`~/.local/share/deepseek-harness/chrome-profile`), so the window is a
   standalone taskbar entry. Chromium ignores `--class` for `--app` windows
   and advertises the class `chrome-<host>__-Default` instead (verified via
   `WAYLAND_DEBUG` + KWin); the `.desktop` entry therefore uses exactly that
   value as `StartupWMClass`, and the launcher keeps it in sync if you
   change `DSH_APP_HOST`. A mismatch can cause a generic taskbar icon;
   on KDE Wayland, the titlebar can still show a generic icon even when
   `StartupWMClass` matches (see Troubleshooting below).
4. If the server is already running, the launcher reuses it and just opens (or
   focuses) the window — launching the app twice behaves like a single app.

## Commands

| Command | Effect |
| --- | --- |
| `deepseek-harness-app` | Open the app window, starting the server if needed |
| `deepseek-harness-app --status` | Report server state, URL and log path |
| `deepseek-harness-app --url` | Print the tokenized app URL |
| `deepseek-harness-app --stop` | Gracefully stop the local server |
| `deepseek-harness-app --restart` | Stop the server, start fresh, open the window |
| `deepseek-harness-app --keep-server` | This launch never stops the server on close |
| `deepseek-harness-app --quit-with-window` | This launch stops the server when the window closes |
| `deepseek-harness-app -- --port 9000` | Pass extra flags through to `dsh web` |

## Configuration

Optional file `~/.config/deepseek-harness/app.conf` (sourced by the launcher):

```bash
DSH_APP_PORT=8787                 # fixed port for the local server
DSH_APP_HOST=127.0.0.1            # bind address
DSH_APP_PACKAGE=@deepseek-ai/dsh  # npm package for the npx fallback
DSH_APP_BROWSER=google-chrome     # force a browser (auto-detected by default)
DSH_APP_QUIT_WITH_WINDOW=0        # 1 = server stops when the window closes
DSH_APP_START_TIMEOUT=120         # server startup wait, seconds
```

## Lifecycle notes

- **Closing the window keeps the server running by default**, so any agent work in
  progress survives and the next launch is instant. Use `--stop` (or set
  `DSH_APP_QUIT_WITH_WINDOW=1`) to tie the server lifetime to the window.
- Server log: `~/.local/state/deepseek-harness/server.log`.
- The window needs a Chromium-based browser (Google Chrome, Chromium, Brave, Edge).
  Firefox has no true app mode; the launcher falls back to a plain Firefox window.

## Troubleshooting

- **Generic Wayland icon in taskbar / app menu / pinned entry:** the window
  class did not match the `.desktop` entry. Fixed: Chromium advertises
  `chrome-<host>__-Default` for `--app` windows (it ignores `--class`),
  so `install.sh` writes exactly that as `StartupWMClass` and the launcher
  keeps it in sync if you change `DSH_APP_HOST`. If you pinned the app
  while it was broken, unpin and pin it again once the icon is correct.
- **Titlebar icon generic but taskbar correct (KDE Wayland):** matching
  `StartupWMClass` alone may not be sufficient. In the confirmed case, KWin
  reported `resourceName: chrome`, `resourceClass: chrome-127.0.0.1__-Default`,
  and `desktopFile: chrome-127.0.0.1__-Default`, while the installed desktop
  entry was `deepseek-harness.desktop`. Explicitly associating the window
  with that entry fixed the titlebar icon without changing the favicon or
  deleting the browser profile.

  To apply the verified local workaround:

  1. With the app window active, press **Alt+F3** and open **More Actions →
     Configure Special Application Settings** (labels may vary by KDE version).
  2. Match the app's window class. With **Match whole window class** enabled,
     the confirmed value is `chrome chrome-127.0.0.1__-Default`; use an exact
     match, not just `chrome`, to avoid affecting unrelated browser windows.
     If you use a different host, inspect the actual window class first.
  3. Add **Desktop file name**, select **Force**, and set its value to
     `deepseek-harness` (no path or `.desktop` extension).
  4. Apply the rule and check the titlebar icon. If needed, close only the app
     window and reopen it from the application menu.

  This is a manual KDE-specific workaround, not an automatic installer fix
  or a guarantee for other Linux desktops. Remove the rule to undo it.
  The earlier favicon/profile explanation was not established as the cause
  of this case; clearing the browser profile is not required for this fix.
- **Launcher does nothing / entry missing after reboot:** never copy
  `./deepseek-harness.desktop` from the repo — it is a template with
  `@PLACEHOLDERS@`. Always re-run `./install.sh` (add `--desktop` if you
  want a launcher file on the Desktop). A stale `server.pid` from before the
  reboot is ignored automatically; use `--restart` if the window opens with
  an outdated URL.
- **Custom `DSH_APP_HOST`:** the window class follows the host
  (`chrome-<host>__-Default`); the launcher updates the installed entry
  on the next launch, no reinstall needed.

## Files

| Path | Purpose |
| --- | --- |
| `bin/deepseek-harness-app` | Launcher (server lifecycle + app window) |
| `deepseek-harness.desktop` | App menu template (`@EXEC@`/`@WMCLASS@` filled in by `install.sh`; never copy it directly) |
| `assets/deepseek-harness.svg` | App icon: white whale (from `favicon-dark.svg` of `@deepseek-ai/dsh-web-frontend`) on a brand-blue rounded square, so it stays visible on light and dark desktop themes |
| `install.sh` | User-scope install/uninstall (`--desktop` for a Desktop launcher) |
