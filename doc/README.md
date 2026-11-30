# pmMac advanced user and developer guide

For a first installation and a list of keyboard shortcuts, see the [user guide](../README.md).

## Install for one user

Run `make install-user` from the checkout. This installs the command in `~/.local/bin`, the shell in `${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/pmmac`, and the icon theme in `${XDG_DATA_HOME:-$HOME/.local/share}/icons/WhiteSur-pmMac`. Make sure `~/.local/bin` is on the Niri session's `PATH`.

When Niri and Quickshell use the same config root, add this to your Niri config.

```kdl
include "../quickshell/pmmac/niri-pmmac.kdl"
```

Add `include "../quickshell/pmmac/colours-pmMac.kdl"` after it for pmMac's window look. Use the absolute paths printed by Make if Niri uses a different config location. When both a user and system copy exist, the user copy takes precedence for `-c pmmac`.

## Customize the shell

Edit `Settings.qml` in the installed configuration directory. Reinstalling preserves that file.

| Setting | What it changes |
| --- | --- |
| `pinnedApps` | Default pinned desktop file IDs. Once you pin or unpin an app in the dock, the saved list takes precedence. |
| `appAliases` | Maps Niri app IDs to desktop file IDs when automatic matching needs help. |
| `outputName` | Shows the shell on a named output such as `eDP-1`. An empty value uses the first available output. Run `niri msg outputs` to see output names. |
| `dockHeight` and `dockHoverScale` | Adjust the dock height and icon magnification. |
| `dockStacks` | Folders shown as stacks at the end of the dock, as XDG names such as `"DOWNLOAD"` or `"DOCUMENTS"`, or as paths. The default is Downloads; `[]` shows none. |
| `showLaunchpadInDock` | Shows or hides the Launchpad button at the start of the dock. |
| `hotCorners` | The action for each screen corner when the pointer rests there: `overview`, `launchpad`, `launcher`, `dashboard`, `notifications`, `assistant`, `wallpaper`, `lock`, or `""` for none. These are the initial selections. Hot Corners are disabled by default and can be enabled or configured per user from the date and time menu. |
| `autoHideDock` | Lets the dock recede and reappear when the pointer reaches the center of the bottom edge. |
| `backgroundBlur` and `surfaceOpacity` | Toggle the compositor blur request and adjust panel transparency. |
| `wallpaperDirectory` | Changes the starting directory in the wallpaper picker. The default can also be set through `PMMAC_WALLPAPER_DIR`. |

Set `PMMAC_LOCALE` in the session environment before starting pmMac to override the language and date locale, for example `pt_PT` or `en_US`. Set `TERMINAL` to a terminal executable for desktop entries marked `Terminal=true`. The fallback list lives in [terminal.sh](../terminal.sh).

User preferences live under `${XDG_STATE_HOME:-$HOME/.local/state}/pmmac`.

| File | Contents |
| --- | --- |
| `dock-pins.json` | Saved desktop file IDs and their dock order |
| `wallpaper.json` | Wallpaper path, Matugen palette, and color intensity |
| `clock-format` | Saved `12` or `24` hour format |
| `do-not-disturb` | `1` while Do Not Disturb is on |

The assistant remembers the last chosen model in `~/.config/ollama-chat/model.conf`, the same file Utumno and quickshell-d77 use.

## Shortcuts and IPC

[Niri's pmMac include](../niri-pmmac.kdl) binds keys to `qsd77 -c pmmac` commands. Put personal overrides after that include in your Niri configuration. Here is an example that also opens the search panel with `Mod+Space`.

```kdl
binds {
    Mod+Space repeat=false { spawn "qsd77" "launcher" "-c" "pmmac"; }
}
```

```sh
qsd77 run -c pmmac
qsd77 launcher -c pmmac
qsd77 ipc call launcher open -c pmmac
qsd77 ipc call osd volumeUp -c pmmac
```

The `launcher`, `launchpad`, `dashboard`, `session`, `wallpaper`, `assistant`, `notifications`, and `emoji` IPC targets each expose `toggle`, `open`, and `close`. `notifications` also has `clear` and `doNotDisturbToggle`, the `media` target has `playPause`, `next`, and `previous`, and the `screenshot` target has `toolbar`, `screen`, `window`, and `selection`. Use `overview toggle` for the compositor's overview and `lockscreen lock` for screen locking. Run the following to inspect the available methods and logs on a system-wide installation.

```sh
XDG_CONFIG_DIRS="/usr/share:${XDG_CONFIG_DIRS:-/etc/xdg}" qs ipc -c pmmac show
XDG_CONFIG_DIRS="/usr/share:${XDG_CONFIG_DIRS:-/etc/xdg}" qs log -c pmmac
```

The command interface gives other compositors a place to attach shortcuts. Window tracking, the overview, logout, and screenshots go through a compositor backend chosen at startup: [Spitfire.qml](../Spitfire.qml) when `XDG_CURRENT_DESKTOP` names spitfire and `NIRI_SOCKET` is unset, [Niri.qml](../Niri.qml) otherwise. Both expose the same properties and functions, so a port to another compositor adds a backend with that interface and a line in `shell.qml` to pick it. On spitfire, [spitfire-pmmac.lua](../spitfire-pmmac.lua) plays the part of `niri-pmmac.kdl`, and [colours-pmMac.lua](../colours-pmMac.lua) that of `colours-pmMac.kdl`.

## Develop on Niri

Run the checkout directly from a Niri session. Use one copy of pmMac at a time in the same session, since the checkout and the installed version share preferences and the wallpaper daemon namespace.

```sh
qs --no-duplicate --path "$PWD"
```

From a second terminal opened in the checkout, inspect logs and call IPC by path.

```sh
qs log --path "$PWD" --tail 40
qs ipc --path "$PWD" show
qs ipc --path "$PWD" call wallpaper open
niri msg --json event-stream
```

| Area | Source |
| --- | --- |
| Shell entry point, panel lifetime, and IPC | [shell.qml](../shell.qml), [TopBar.qml](../TopBar.qml), [PopupSurface.qml](../PopupSurface.qml) |
| Window and workspace state, and dock behavior | [Niri.qml](../Niri.qml), [window-state.py](../window-state.py), [Spitfire.qml](../Spitfire.qml), [Dock.qml](../Dock.qml) |
| Desktop entries, matching, pins, and launch | [Applications.qml](../Applications.qml), [terminal.sh](../terminal.sh) |
| Notifications | [Notifications.qml](../Notifications.qml), [NotificationBanners.qml](../NotificationBanners.qml), [NotificationPanel.qml](../NotificationPanel.qml), [NotificationCard.qml](../NotificationCard.qml) |
| Ollama assistant | [Assistant.qml](../Assistant.qml), [AssistantPanel.qml](../AssistantPanel.qml) |
| Audio, battery, brightness, and network | [Controls.qml](../Controls.qml), [ControlPanel.qml](../ControlPanel.qml), [NetworkPanel.qml](../NetworkPanel.qml), [Osd.qml](../Osd.qml) |
| Wallpaper, colors, and interface strings | [Wallpaper.qml](../Wallpaper.qml), [wallpaper.py](../wallpaper.py), [Theme.qml](../Theme.qml), [Texts.qml](../Texts.qml) |
| pmMac Files | [files.qml](../files.qml), [FilesWindow.qml](../FilesWindow.qml), [FilesSidebar.qml](../FilesSidebar.qml), [FilesToolbar.qml](../FilesToolbar.qml), [FilesView.qml](../FilesView.qml), [FilesOps.qml](../FilesOps.qml) |
| Wayland session lock and PAM | [locker.qml](../locker.qml), [LockSurface.qml](../LockSurface.qml) |

On Niri, the dock listens to Niri's event stream. When you hide an app, pmMac moves its windows to **pmMac Hidden**. The helper records their origin for the current Niri session, and restores them to their original workspaces when those still exist. On spitfire, the dock lists windows through wlr-foreign-toplevel-management, and hiding an app minimizes its windows; spitfire puts them back on their own workspaces. Screenshots on spitfire go through `spitfirectl screenshot` (spitfire 0.10+), or `grim`, `slurp`, and `wl-copy` on older versions, and go to the Screenshots folder of `xdg-user-dir PICTURES`. The locker runs as a separate Quickshell instance and uses the Amorphis PAM policy.

## pmMac Files (preview)

`files.qml` is a small file manager in pmMac's style, laid out like Dux Files: a sidebar with favorites, GTK bookmarks, removable drives, the computer, and the trash, then a toolbar, the folder listing, and a status bar. `make install` adds a **Files** entry to the launcher. Start it from there, with `pmmac files [folder]`, or straight from the checkout.

```sh
pmmac files ~/Downloads
qs --path "$PWD/files.qml"
```

Quick Look previews images, text and code, PDFs (first page, with `pdftoppm` from Poppler), audio and video (with QtMultimedia), and folders. It needs `gio` from GLib for the trash and Open With, `xdg-open` and `xdg-mime` from xdg-utils, `wl-copy` and `wl-paste` from wl-clipboard, `lsblk` and `udevadm` for the drive list, `udisksctl` from UDisks to mount drives, and coreutils. It follows pmMac's wallpaper colors, blur, and transparency settings.

- **Clipboard**. Copy and Cut put the files on the system clipboard, so other apps can paste them. Paste takes files copied in other apps too.
- **Drag and drop**. Drag items to a folder, a place in the sidebar, or another app. Within one drive they move, and between drives they copy. Items dropped from other apps are usually copied. Drag across empty space to select with a rectangle.
- **Open With**. Pick an app from those registered for the item's type, and optionally make it the default.
- **Drives**. Removable drives appear in the sidebar even before they are mounted. Click one to mount and open it, and use ⏏ to unmount it and power it off.
- **Copies**. The status bar shows how much of a copy or move has arrived, with a button to cancel it. A cancelled copy leaves nothing half done.
- **Trash**. Put Back returns items to where they were deleted from.

| Keys | Action |
| --- | --- |
| Enter, double-click | Open |
| Backspace, Alt + Up | Enclosing folder |
| Alt + Left, Alt + Right | Back and forward |
| Ctrl + L | Type a path |
| Ctrl + F | Search this folder |
| Ctrl + 1, Ctrl + 2 | Icons or list |
| Shift + arrows, Home, End | Extend the selection |
| Ctrl + arrows, Ctrl + Space | Move the focus, then add or remove the focused item |
| Ctrl + H | Show hidden files |
| Ctrl + C, Ctrl + X, Ctrl + V | Copy, cut, and paste |
| Delete | Move to the trash, or delete for good inside the Trash |
| Shift + Delete | Delete for good, after confirming |
| F2, Ctrl + Shift + N | Rename, new folder |
| Menu, Shift + F10 | Context menu |
| Typing a name | Jump to it |
| Space | Quick Look: preview the item, keep using the arrow keys, and press Space or Escape to close |

When a name is taken, Files asks whether to keep both, skip, or replace. Keeping both names the copy like `photo (2).jpg`.

## Packaging and offline installation

```sh
stage=$(mktemp -d)
make install DESTDIR="$stage"
```

The default layout is `/usr/share/quickshell/pmmac`, `/usr/bin/pmmac`, and `/usr/share/icons/WhiteSur-pmMac` within the staging root. The [Makefile](../Makefile) accepts `PREFIX`, `BINDIR`, `CONFIG_HOME`, and `DATA_HOME` overrides. For a config root outside Quickshell's normal lookup, add that root to the Niri session's `XDG_CONFIG_DIRS`.

For offline installation, pass `WHITESUR_ARCHIVE=/path/to/whitesur.tar.gz` to Make with the exact archive pinned in the Makefile. Run `sudo make install-icons` to reinstall only the system icon theme.

## Credits

- [quickshell-d77](https://github.com/dani-77/quickshell-d77/tree/dc4edacd5e5c975e698f2729da5454dbb87b39fb) informed the IPC and wallpaper integration.
- [Utumno](https://github.com/dani-77/utumno/tree/a8994a68914b474559d9f4d75317ba5890031206) provided the basis for the lock surfaces and PAM conversation.
- [Utumno's Ollama chat](https://github.com/dani-77/utumno/blob/26307c64ad9f2ff95e15d54be380a3bdb7a9fe0e/ollamachat/OllamaChat.qml) is the basis of the assistant.
- [WhiteSur Icon Theme](https://github.com/vinceliuice/WhiteSur-icon-theme) by vinceliuice and contributors provides the icons.
- [Dux Files](https://github.com/duxlabs-dev/dux-files/tree/da72b6d52534c148da3fb321702255ec03b04752) by Avenge Media LLC (MIT) inspired the layout and behavior of pmMac Files.
- Emoji names and keywords come from [Unicode](https://www.unicode.org/) emoji data and [CLDR](https://cldr.unicode.org/) annotations, under the [Unicode License v3](https://www.unicode.org/license.txt).
