# hypr-rice

[Русский](README.md) · **English**

A ready desktop for Arch Linux: Hyprland 0.57+ (Lua config), menus and windows in Quickshell, a Waybar
bar. Eight themes and a catalog of more. A theme changes everything at once: colours and fonts, window
animations, wallpapers, the lock screen and the SDDM login screen, the menus, the bar, the volume window,
the screenshot animation and sound, and the look of the programs.

![themes](docs/themes.jpg)

## Install

On a fresh Arch (or Arch-based: CachyOS, EndeavourOS, …) system, logged in as your normal user:

```sh
curl -fsSL https://raw.githubusercontent.com/larion928/hypr-rice/main/install.sh | bash
```

The installer asks everything up front and then runs unattended:

1. **sudo password**, once.
2. **Existing rice.** If another desktop is configured (`~/.config/hypr`, `waybar`, `rofi`,
   `dunst`, …) it asks first and moves it to `~/.rice-backup-<date>/`. Nothing is deleted.
3. **Programs.** A checklist (space to tick, enter to go on; nothing is ticked by default):
   browsers (Firefox, Chromium, Brave, Zen, LibreWolf, Vivaldi), AyuGram, Telegram, Discord,
   Steam, Proton for `.exe`, osu!, Prism Launcher, Claude Code, Code-OSS, OBS, LibreOffice, Happ
   and others, about a hundred in all, see [`packages/apps.txt`](packages/apps.txt).
4. **Install.** Hyprland and everything the rice needs, configs, the SDDM login screen (Hyprland
   preselected), GTK theme, icons, the WhiteCat cursor, services, Fn Lock on Lenovo IdeaPads,
   the claude theme.

Reboot afterwards: the login screen comes up with Hyprland selected.

### Next to another desktop

When another rice or desktop is found (niri, KDE, GNOME, another Hyprland rice, …) the installer asks:

- **Replace.** The old configs move to `~/.rice-backup-<date>/`; Hyprland becomes the default.
- **Side by side.** Nothing of the other desktop is touched; you pick one on the login screen.
  The rice keeps its waybar and kitty configs in `~/.config/hypr-rice/`, its notification daemon
  and portal restarts run only inside Hyprland, and the other desktop keeps its `~/.config/waybar`,
  `kitty`, `mako`, `fish`. Only a foreign Hyprland config is replaced. The GTK theme (Thunar, file
  dialogs) stays shared. You may keep your own login screen; Hyprland shows up in its session list.

### Snapshots and uninstall

Before rice installs or removes packages, it creates an immutable `baseline` snapshot of the settings it may
change, service states, and the package list with install reasons. Snapshots live in
`~/.local/share/hypr-rice/snapshots` and their SHA-256 checksums are verified before restoration. User settings
are saved daily; seven daily and four weekly points are kept. `rice snapshot` creates one manually and
`rice snapshots` lists them. Uninstall always makes a separate safety snapshot first.

`rice uninstall` can restore the pre-install state, restore another snapshot, or only remove the rice's files
without restoring settings. Packages can be kept, restored to the selected snapshot, or left with a reminder
seven days later. “Full removal” restores the baseline and packages, then deletes the rice's repository,
settings, cache, snapshots and old `.rice-backup-*` folders. User documents, wallpapers and screenshots stay.

Package rollback covers only pacman/AUR operations recorded in the rice's journal; Flatpak is not included.
It does not undo general Arch upgrades or restore exact old package versions; that requires a whole-filesystem
snapshot.

### When something is blocked

- **AUR unreachable** (`TLS connect error … unexpected eof`): nothing to do. AUR packages come
  prebuilt and signed from [hypr-rice-pkgs](https://github.com/larion928/hypr-rice-pkgs), which
  GitHub rebuilds weekly; anything missing there is built from the GitHub mirror of the AUR.
- **pacman mirrors stall** (`Operation too slow`): downloads are retried up to 6 times, with
  fallback mirrors from the second retry (the original list is kept as
  `/etc/pacman.d/mirrorlist.rice-backup`).

## Themes

`claude`, `night`, `hacker`, `cyberpunk`, `frieren`, `sakura`, `coffee`, `ocean`.

More themes, in packs, are in the [catalog](https://github.com/larion928/hypr-rice-themes) (`mr-robot` in the
"hacker+" pack, for one): Alt+F2 → Тема → "Каталог…", `rice themes` or "Темы из каталога" in the `rice` menu.
The rice's author has read and signed every catalog theme; one is installed only when the signature and the
checksum match, and `rice update` keeps it current.

Switch with Alt+Shift+T (theme cards in their own colours), the launcher ("Тема …") or
`changetheme <theme>` in a terminal. The lists show the rice's eight themes first, then the user's own and the
catalog's, in the order they came.

Programs follow the theme:

- **Browsers.** Firefox, Zen and LibreWolf: colours, font, rounding, the wallpaper behind the tabs, the
  theme's emblem as the menu button, a new tab page with the wallpaper and the theme's name. Chromium, Brave
  and Chrome: a theme with the colours, the wallpaper on the new tab page and the emblem. Browsers pick the
  theme up on their next start.
- **The rest.** Code-OSS, AyuGram and Telegram, Discord (Vesktop), Obsidian, kitty, GTK and Thunar,
  drift, neoHtop.

Any theme can be adjusted: Alt+F2 → Тема → a theme → "Изменить". Fonts, colours (and the Papirus folder
colour), wallpapers, the bar layout, the icon theme and the battery drawing, the cursor, windows (gaps,
border, rounding, opacity, blur, animation speed). Only what differs from the theme is saved, and "Сбросить"
brings the theme back as it was. Themes can be copied, exported to a file and imported.

**Wallpapers.** A theme has several; they can be added, switched off and removed. Wallpapers can be
animated: a GIF or a video, or a video wallpaper from Wallpaper Engine you subscribed to in the Steam
Workshop (Wallpaper Engine scenes are programs and cannot be added). Animated wallpapers freeze while
fullscreen windows (a game, a video) cover them completely: less load.

## Bar

The bar's modules are clickable:

| Module | Click |
|---|---|
| network | Wi-Fi panel: networks, the password typed in place, the current connection and VPN, "forget"; right click: nmtui |
| sound | pavucontrol |
| player | the player card (below) |
| phone | the phone menu (below); the charge while a paired phone is in reach |
| power mode | saver → balanced → performance |
| battery | right click: battery care (Lenovo IdeaPad) |
| updates | shows up when there are some; click: `rice upgrade` |
| bell | notification history |
| camera | screenshot gallery |
| gear, "?", palette, power button | settings, help, theme picker, exit menu |

Rearrange the bar by dragging: Alt+F2 → Тема → a theme → "Изменить" → Панель. Modules that are not on
the bar by default (tray, Bluetooth, brightness and more), module icons and the bar at the top or bottom
are there too. A layout is saved for one theme or for all of them.

## Menus

Every menu opens in the current theme's colours and fonts; pressing its key again closes it, so does Esc.

| Menu | Open | What is in it |
|---|---|---|
| Launcher | Alt+R | programs and the rice's commands: themes, settings, network, power, exit; search understands text typed in the wrong layout |
| Settings | Alt+F2 | monitors, keys, themes, features, dictionary (below) |
| Help | Alt+F1 | every hotkey, read from the config, and the files for your own settings |
| Theme picker | Alt+Shift+T | every theme as a card |
| Exit | Alt+M | lock, log out, suspend, reboot, power off (the dangerous ones on a second press) |
| Games | Alt+G | the game library (below) |
| Clipboard | Alt+Shift+V | the last 100 copied entries, search; switched on in Features |
| Notifications | bell | history by day, search, do not disturb |
| Player | "Плеер" module on the bar | cover, track, seek bar, buttons, volume, the source to show when several programs play; a wallpaper clip's sound |
| Wallpaper sound | "Звук обоев" module on the bar (Тема → Панель) | the wallpaper clip's card: cover, sound on/off, volume; right click switches the sound, the wheel changes the volume |
| Screenshots | camera on the bar | every shot, preview, copy, delete |
| Phone | "Телефон" module on the bar | KDE Connect: charge, find the phone, ping, send files and the clipboard, the phone's files in Thunar, pairing; switched on in Features |

The media keys control the same player the card shows. When a program needs administrator rights, a
window in the theme's style asks for the password. Volume and brightness changes show in the theme's window.

## Screenshots

| Keys | |
|---|---|
| Print | a region (drag) or a window (click), Enter: the whole screen, Esc: cancel |
| Shift+Print | the whole monitor at once |
| Alt+Shift+Print | read the text in a region (Russian and English) onto the clipboard |
| Alt+Shift+C | colour picker: a magnifier over the screen, a click copies the point's colour as `#rrggbb` |

A shot is saved to `~/Pictures/screenshots` and copied to the clipboard. Each theme has its own shot
animation and sound.

## Settings (Alt+F2)

The settings window opens with Alt+F2, the gear on the bar or from the launcher.

- **Monitors.** Arrange by dragging, resolution, refresh rate, scale, on/off. Applied at once; unless you
  press "Оставить" within 15 seconds, everything goes back. Saved to `~/.config/hypr/monitors.lua`.
- **Keys.** Change any hotkey ("Изменить", then press the new combo), disable or reset it, add your own
  "combo → command", switch the main modifier Alt ↔ Super. Taken combos are highlighted. Your changes
  live in `~/.config/hypr/binds-user.lua`.
- **Theme.** Every theme, editing a theme (see Themes), the theme catalog, import, copy, export, reset, delete.
- **Features.** Parts of the rice that can be switched off (list below). When a feature needs a package, the
  window offers to install it. The input and experimental features are switched on after a warning that they
  may get in the way, and how to switch them off. The same from a terminal: `rice features`,
  `rice features on|off <id>`.
- **Dictionary** (while the typo fix or the automatic layout fix is on). Your own words, which the typo fix and
  the automatic layout fix know besides the dictionary: add one (`word` or `word/model`, then the word declines
  like the model: `горутина/машина`), remove one. Alt+Shift+Enter adds there too. Kept in
  `~/.config/hypr-rice/words-ru.dic` and `words-en.dic`.

### Features

Each one with its name in the Функции tab and whether it is on right after the install.

**Animations**

- **Window animations** (Анимации окон, on). Windows, workspaces and menus appear and disappear smoothly.
- **Screenshot animation** (Анимация скриншота, on). After a screenshot the theme's animation plays. Without it the screen can be used at once.

**Sound**

- **Shutter sound** (Звук затвора, on). A click on a screenshot, each theme has its own.

**Screenshots**

- **Text recognition** (Распознавание текста, on). Alt+Shift+Print: select an area, and its text (Russian or English) is copied to the clipboard.
- **Colour picker** (Пипетка, on). Alt+Shift+C: a magnifier appears, a click copies the colour of the point as #rrggbb.

**Input**

- **Three-finger swipe** (Свайп тремя пальцами, on). Three fingers left or right on the touchpad switch the workspace. With scrolling windows three fingers move the tape and four switch the workspace.
- **Clipboard history** (История буфера обмена, off). Alt+Shift+V: the last 100 copied entries (up to 100 MB). Switching it off deletes the history.
- **Layout fix** (Исправление раскладки, off). Alt+Shift+Space types the last word again in the other layout, pressing it again brings the word back. Alt+Ctrl+Space does the same with the selected text. Keystrokes are not recorded anywhere, only the current word is kept in memory. Needs the `input` group, the window offers to add it.
- **Automatic layout fix** (Автоисправление раскладки, off). A word typed in the wrong layout is fixed by itself after the space. Undo: Alt+Shift+Space. Not in fullscreen windows. Works only together with the layout fix. Programs where it is not wanted: `exclude` in `~/.config/hypr-rice/layout-fix.json`.
- **Typo fix** (Исправление опечаток, off, experimental). Alt+Shift+Space on a word with a typo: the first press changes the layout, the next ones go through the suggestions, after the last one the word as typed comes back. The words you type most come first: for that the rice counts which dictionary words you type (in ~/.config/hypr-rice; a password gets there only if it is an ordinary word). Alt+Shift+Enter adds the last word to your words, and an unknown word left after going through the suggestions is added by itself. The list is on the Словарь tab. Works only together with the layout fix. The counts are kept in `~/.config/hypr-rice/words-ru-used.json` and `words-en-used.json`, your words in `words-ru.dic` and `words-en.dic`.

**Windows**

- **Scrolling windows** (Прокрутка окон, off, experimental). Windows line up in columns on an endless tape, as in niri. Alt+P changes the column width, Alt+Shift+P fits the visible columns on the screen.

**Look**

- **Blur under menus** (Размытие под меню, on). The background under the launcher, notifications and other menus is blurred. Without blur the graphics card has less work.

**Wallpapers**

- **Pausing animated wallpapers** (Пауза анимированных обоев, on). The wallpaper stops while a fullscreen window covers it entirely. Less load in games and when watching videos.
- **Wallpaper sound** (Звук обоев, off). A wallpaper clip plays with its own sound. The sound fades out while a fullscreen window covers the wallpaper, another player is playing or the screen is locked. The volume is in the player on the bar.
- **Colour with the clip** (Цвет в такт клипу, on). If the theme can (Средневековье), the menus, the bar and the window borders turn grey with the wallpaper clip and get their colour back when the clip does.

**System**

- **Daily system check** (Ежедневная проверка системы, on). Once a day checks the system (rice doctor) and sends a notification if it found something.

**Devices**

- **Mounting USB disks automatically** (Автомонтирование USB-дисков, on). USB sticks and memory cards are mounted by themselves. While a disk is plugged in, its icon is on the bar (Тема → Панель → Трей). Eject it from the icon or in Thunar.
- **Disk notifications** (Уведомления о дисках, off). A notification when a disk is mounted (with an "Открыть" button) and when it is removed. Works only together with automatic mounting.
- **Phone (KDE Connect)** (Телефон (KDE Connect), off). The phone's charge on the bar (Тема → Панель → Телефон), a click opens the menu: find the phone, send files and the clipboard, open the phone's files. Thunar gets the item "Отправить через KDE Connect". When ufw closes ports 1714-1764, the window offers to open them.

## Games

- **Library** (Alt+G): games as cards with covers, search, Enter starts one. Add a `.exe` (run through
  Proton), an AppImage, any program file, an installed program or a Steam game. The library is
  `~/.config/hypr-rice/games.json`; rice updates do not touch it.
- **`.exe` by double click.** Windows programs (`.exe`, `.msi`, `.bat`, `.lnk`) open through Proton.
  Which Proton: `rice proton` (the latest UMU-Proton by default).
- **Tuning:** `rice games`, each part on or off: GameMode (CPU and disk priority while a game runs),
  NTSync, tearing for fullscreen games, the linux-zen kernel.

## Devices

- **Mouse.** `mouse-sens` sets the sensitivity live. `rice mouse-test`: lead the mouse along a ruler with
  the left button held, and the test measures the sensor's angle (and offers the rotation that undoes it),
  the resolution and the polling rate. The settings live in `~/.config/hypr/devices.lua`.
- **USB sticks and memory cards** mount by themselves (the automount feature).
- **Lenovo IdeaPad:** Fn Lock, battery care (charging stops at ~60%, right click on the battery).

## System

- **Power.** Saver (no turbo boost, GPU at its lowest), balanced and performance: the bar module or the
  launcher (`power-mode`).
- **Updates.** A bar icon with their count (repositories and AUR); a click runs `rice upgrade`.
- **System check.** `rice doctor` finds what is broken, explains why and what to do; `--fix` offers the
  cure. Once a day the check runs by itself and sends a notification if it found something.
- **Package cache** of pacman and yay stays under 200 MB; SSDs get a weekly TRIM.
- **Signed updates.** Every commit of the rice is signed with the author's key. The first install
  remembers the key in `~/.config/hypr-rice/allowed_signers`, and `rice update` (or running the
  installer again) refuses a GitHub version signed by anyone else.

## The `rice` manager

The install leaves a `rice` command. Its menu opens in a terminal or from the launcher
("Менеджер райса"):

| Command | What it does |
|---|---|
| `rice apps` | install more programs: the same checklist, installed ones ticked |
| `rice remove` | remove programs from the list |
| `rice themes` | themes from the catalog: the ticked ones are installed, `rice themes install\|remove <theme or pack>` |
| `rice update` | update the rice from GitHub: its files and missing packages (your theme and this machine's settings stay; the system is not upgraded) |
| `rice upgrade` | upgrade the system and programs, AUR included |
| `rice features` | the rice's features: the list, `rice features on\|off <id>` |
| `rice games` | game tuning: GameMode, NTSync, tearing, linux-zen |
| `rice proton` | which Proton runs `.exe` files: the latest UMU-Proton (default) or any from ProtonPlus |
| `rice doctor` | check the system and the rice; `--fix` cures, `--full` adds the slow checks |
| `rice repair` | repair: SDDM login screen, GTK theme, services, features |
| `rice mouse-test` | the mouse sensor's angle (and the rotation that undoes it), resolution, polling rate |
| `rice report` | write `~/rice-report.txt` to send to whoever helps you |
| `rice snapshot` / `rice snapshots` | create a snapshot / list restore points |
| `rice uninstall` | remove the rice, with a choice of settings and package restoration |

## Your own settings

`rice update` replaces the rice's files with new versions without a backup (a backup is made only on the
first install). Keep your changes in these files; updates leave them alone:

| File | What |
|---|---|
| `~/.config/hypr/user.lua` | Hyprland: window rules, autostart, variables, any Lua. Loaded last, so it can override anything. Apply: `hyprctl reload` |
| `~/.config/hypr/binds-user.lua` | hotkeys (written by the Alt+F2 window) |
| `~/.config/hypr/monitors.lua` | monitors (written by the Alt+F2 window) |
| `~/.config/hypr/devices.lua` | mouse and touchpad (`mouse-sens`, `rice mouse-test`) |
| `~/.config/hypr-rice/theme-edits.json` | theme edits (written by the Alt+F2 window) |
| `~/.config/hypr-rice/features.json` | which features are on (written by the Alt+F2 window and `rice features`) |
| `~/.config/hypr-rice/words-ru.dic`, `words-en.dic` | your own words for the typo fix (written by the Alt+F2 window and Alt+Shift+Enter) |
| `~/.config/hypr-rice/games.json` | the game library (written by the Alt+G window) |
| `~/.config/fish/user.fish` | fish: aliases, `PATH`, variables |
| `~/.config/hypr-rice/kitty/user.conf` | kitty: font, opacity, your own keys |
| `~/.config/hypr-rice/waybar/user.css` | bar styles on top of the theme. Apply: `waybar-start` |
| `~/.config/hypr-rice/waybar/config.local.json` | bar modules on top of `config.base.json` |

The same list is in the Alt+F1 help.

## Keys

The main modifier is Alt; the settings can switch it to Super. The full list: Alt+F1.

| Keys | |
|---|---|
| Alt+R | launcher |
| Alt+Enter | kitty terminal |
| Alt+B | default browser |
| Alt+E | files (Thunar) |
| Alt+G | games |
| Alt+F1 / Alt+F2 | help / settings |
| Alt+Shift+T | theme picker |
| Alt+Shift+V | clipboard history |
| Alt+M | exit menu |
| Alt+I | lock the screen |
| Alt+C | close the window |
| Alt+V | window floating / tiled |
| Alt+arrows | focus the neighbouring window |
| Alt+Shift+H/J/K/L | swap the window with its neighbour |
| Alt+H/J/K/L | resize the window |
| Alt+1…0 / Alt+Shift+1…0 | go to a workspace / send the window there |
| Alt+S / Alt+Shift+S | the hidden workspace / send the window there |
| Alt+Tab | the previous workspace |
| Print, Shift+Print, Alt+Shift+Print, Alt+Shift+C | screenshots, text, colour picker (see Screenshots) |
| Alt+Shift+O | restart the bar |
| Alt+Shift+Space / Alt+Ctrl+Space | the last word / the selected text in the other layout (the "Исправление раскладки" feature); with "Исправление опечаток", the dictionary's suggestions for a misspelt word |
| Alt+Shift+Enter | learn the last word into your own dictionary (with "Исправление опечаток" or "Автоисправление раскладки") |
| Super+F12 | key passthrough for virtual machines (QEMU windows and others switch it on themselves) |

## Installer options

Environment variables before `bash`, e.g. `curl … | RICE_THEME=ocean bash`:

| Variable | |
|---|---|
| `RICE_THEME=ocean` | theme after the install |
| `RICE_APPS=steam,obs,firefox` | programs without the checklist (`all`, `none`) |
| `RICE_ASSUME=y` | answer yes to every question (unattended install) |
| `RICE_MODE=coexist` | install next to another desktop without asking (`replace` to replace it) |
| `RICE_BRANCH=dev` | install from another branch |

## Layout

```
install.sh        bootstrap: downloads the repository and runs rice install
rice              the rice manager; its parts are in lib/
doctor/           rice doctor: checks of the system and the rice, and their cures
sync.sh           (author) gather the rice into the repo and push dev; --release publishes to main
packages/         base.txt (repositories), aur.txt, apps.txt (program catalog)
home/             copied into ~ ; __HOME__ becomes your home folder
system/           root helper (folder colour, SDDM, power), SDDM config, Fn Lock, package repository key
tests/            run.sh: tests of the manager and the scripts; python/: tests of the Python scripts;
                  qml/: the Quickshell menus offscreen (what they do: qml/BEHAVIOUR.md)
```

Tests change nothing on the system: each gets an empty fake `$HOME`, and pacman and sudo are stubs.

A theme lives in `home/.config/hypr/themes/<name>/`: `palette.json`, `ui.json`, `hypr.lua`,
`style.css` (waybar), `histui.css`, `hyprlock.conf`, `screenshot.qml`, `battery.py` (battery icon),
`shutter.wav` and wallpapers. Program configs are generated from the palette by
`~/.config/hypr/scripts/themegen.py`; the code for each program is in `scripts/apptheme/`.
The menus are `home/.config/quickshell/shell/`, one Quickshell shell for all of them.

## License

Scripts and configs: [GNU GPL v3 or later](LICENSE). Wallpapers, the WhiteCat cursor and the bundled
neoHtop belong to their authors and are not under the GPL; see [THIRD-PARTY.md](THIRD-PARTY.md) for sources.
