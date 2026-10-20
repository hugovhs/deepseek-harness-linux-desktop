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

1. `deepseek-harness-app` starts `npx --prefer-offline @deepseek-ai/dsh web --no-open`
   on a fixed port (`127.0.0.1:8787` by default) in its own process group.
2. The server prints a session URL containing a `?token=…` auth token; the launcher
   captures it into `~/.local/state/deepseek-harness/url` (mode 600).
3. It opens `google-chrome --app=<url>` with a dedicated browser profile
   (`~/.local/share/deepseek-harness/chrome-profile`), so the window is a
   standalone taskbar entry. Chromium ignores `--class` for `--app` windows
   and advertises the class `chrome-<host>__-Default` instead (verified via
   `WAYLAND_DEBUG` + KWin); the `.desktop` entry therefore uses exactly that
   value as `StartupWMClass`, and the launcher keeps it in sync if you
   change `DSH_APP_HOST`. Without that match the taskbar/titlebar fall back
   to the generic Wayland icon.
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
DSH_APP_PACKAGE=@deepseek-ai/dsh  # npm package to boot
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
- **Titlebar icon generic but taskbar correct:** the titlebar icon is set
  by Chrome from the page's favicon and kept in the dedicated browser
  profile (`~/.local/share/deepseek-harness/chrome-profile`). In our tests
  a fresh profile shows the white whale while a reused one can fall back to
  the generic icon; not currently being pursued. As extra robustness, the
  dsh frontend could add one unconditional favicon line to its
  `dist/index.html` (`<link rel="icon" type="image/svg+xml"
  href="./favicon.svg" />`), since today it only ships
  `media="(prefers-color-scheme: …)"` icons, which Chromium's app-window
  icon picker sometimes ignores.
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
