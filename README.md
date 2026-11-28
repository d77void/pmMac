<p align="center">
  <img src="assets/logo.png" width="128" alt="pmMac logo">
</p>

<h1 align="center">pmMac · Poor Man’s Mac</h1>

<p align="center">
  A macOS-inspired desktop shell for Niri on Wayland, built with Quickshell.
</p>

---

## Install

### 1. Get the prerequisites

Install **Niri 26.04 or newer**, **Quickshell 0.3.2 or newer** with its Wayland, Networking, and Qt Quick modules, **Python 3**, **`gtk-launch`** from GTK, and **qsd77** for the keyboard shortcuts. Make sure `qsd77` is on your Niri session's `PATH`. [qsd77](https://github.com/dani-77/qsd77)

To download and install from the checkout, have Git, GNU Make, Bash, curl, tar, coreutils, and `gtk-update-icon-cache` available. Add the services you want to use.

| Feature | What to install |
| --- | --- |
| Wallpapers and matching colors | `awww`, `awww-daemon`, and Matugen 4 |
| Network panel | NetworkManager. Add `nm-connection-editor` for advanced connection settings. |
| Volume, brightness, and battery | PipeWire, `brightnessctl`, and UPower |
| Power modes and session actions | power-profiles-daemon and either elogind or systemd-logind |
| Assistant | A local [Ollama](https://ollama.com) service and `curl`. `nvidia-smi`, `rocm-smi`, or `lspci` help suggest a model size. |
| Screen locking | Quickshell with PAM support and the `/etc/pam.d/amorphis` policy from [Amorphis](https://github.com/dani-77/amorphis) |

### 2. Install pmMac and the icons

```sh
git clone https://github.com/d77void/pmMac.git
cd pmMac
sudo make install
```

The installer puts pmMac in `/usr/share/quickshell/pmmac`, installs the `pmmac` command, and downloads and verifies its WhiteSur icon theme. If you prefer an install for your account only, see the [per-user instructions](doc/README.md#install-for-one-user).

### 3. Start it in Niri

Add this line at the end of `~/.config/niri/config.kdl`, or in your Niri config under `$XDG_CONFIG_HOME` if you use a custom config directory.

```kdl
include "/usr/share/quickshell/pmmac/niri-pmmac.kdl"
```

This enables pmMac and its keyboard shortcuts at the next login. If this file starts another desktop shell, comment out its startup line before logging in with pmMac.

To give app windows pmMac's look as well (rounded corners, soft shadows, a thin glass edge instead of the focus ring, and shadows under pmMac's panels), add this line after it.

```kdl
include "/usr/share/quickshell/pmmac/colours-pmMac.kdl"
```

It asks apps to leave out their own title bars, so restart open apps afterwards. Settings you write after this line still take precedence.

Open a terminal in Niri to check the configuration and start pmMac now.

```sh
niri validate --config "${XDG_CONFIG_HOME:-$HOME/.config}/niri/config.kdl"
pmmac run --daemonize
```

## Use pmMac

- **Dock**. Click an app to launch or focus it. Click it again while focused to hide its windows, then click once more to bring them back. Right-click to pick a window or pin or unpin the app.
- **Search**. Type an app name and press Enter to launch it. Use the arrow keys to move between results and Escape to close the panel.
- **Control Center**. Adjust volume and brightness, open **Network** to connect to Wi-Fi, or click **Battery** to cycle through the available power modes. The top bar shows the battery percentage and charging state.
- **Wallpaper**. Open the wallpaper picker and choose an image. It starts in `~/Wallpaper`. The color intensity slider controls how much the wallpaper colors tint the shell.
- **Clock**. Click the date or time in the top bar to switch between 24-hour and 12-hour formats. pmMac remembers your choice.
- **Assistant**. Click the colored orb at the right end of the top bar to chat with a model running on your computer through Ollama. Pick or download a model from the list at the top. If none is installed, pmMac downloads `qwen2.5:0.5b`. Press Escape to stop a reply. Closing the panel clears the conversation and unloads the model.
- **Screenshots**. Press Mod + Shift + 3 for the whole screen or Mod + Shift + 4 to select an area. Mod + Shift + 5 opens a toolbar to capture the screen, the active window, or a selection, with an optional 5 or 10 second timer and the pointer shown or hidden. Each screenshot is copied to the clipboard and saved by Niri (in `~/Pictures/Screenshots` unless you set `screenshot-path`), and a thumbnail appears in the bottom-right corner for a few seconds; click it to open the picture.
- **Session**. Click the pmMac icon at the left of the top bar for screen lock, suspend, and other session actions.

The interface supports English and European Portuguese. The date follows your session locale.

## Keyboard shortcuts

`Mod` means the key configured as the Niri modifier, usually Super.

| Shortcut | Action |
| --- | --- |
| Mod + Ctrl + Space | Search applications |
| Mod + Ctrl + Shift + C | Open Control Center |
| Mod + Ctrl + W | Open the wallpaper picker |
| Mod + Ctrl + S | Open the session menu |
| Mod + Ctrl + A | Open the assistant |
| Mod + Ctrl + O | Open Niri's overview |
| Mod + Shift + 3 / 4 / 5 | Screenshot the screen, a selection, or open the screenshot toolbar |
| Mod + Alt + L | Lock the screen |
| Volume and brightness keys | Adjust the level and show its percentage |

See the [advanced user and developer guide](doc/README.md) for customization, diagnostics, and packaging.

pmMac is released under the [MIT License](LICENSE). [WhiteSur](https://github.com/vinceliuice/WhiteSur-icon-theme) is distributed under its own GPL-3.0 license.
