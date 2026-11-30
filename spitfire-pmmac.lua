-- pmMac for spitfire: starts the shell at login and adds its shortcuts,
-- the same ones niri-pmmac.kdl gives Niri. Load it near the end of
-- ~/.config/spitfire/config.lua, after your own key bindings:
--
--   dofile("/usr/share/quickshell/pmmac/spitfire-pmmac.lua")
--
-- pmMac draws its own bar, so this also turns spitfire's built-in bar off.

spitfire.bar = { enable = false }

spitfire.autostart({
  -- Apps that start through D-Bus activation, such as Geary or Telegram
  -- opened from pmMac, inherit the session bus's environment, which on
  -- sessions without systemd lacks the Wayland display, so they fail to
  -- open.
  "dbus-update-activation-environment WAYLAND_DISPLAY DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE",
  "pmmac run",
})

local function pmmac(...)
  local args = table.concat({ ... }, " ")
  return function() spitfire.spawn("qsd77 " .. args .. " -c pmmac") end
end

-- spitfire uses the first matching binding, so drop any earlier one for
-- the same keys: like the Niri include, pmMac's shortcuts win.
local function bind(mods, key, fn, title)
  spitfire.unbind(mods, key)
  -- The title lists the binding in spitfire's hotkey overlay (0.10+);
  -- older spitfire versions ignore it.
  spitfire.bind(mods, key, fn, title)
end

bind("Mod4+Ctrl", "space", pmmac("launcher"), "pmMac search")
bind("Mod4+Ctrl", "g", pmmac("ipc call launchpad toggle"), "Launchpad")
bind("", "XF86LaunchA", pmmac("ipc call launchpad toggle"))
bind("Mod4+Ctrl", "n", pmmac("ipc call notifications toggle"), "Notification Center")
-- macOS screenshot keys: whole screen, a selection, and the toolbar.
bind("Mod4+Shift", "3", pmmac("ipc call screenshot screen"), "Screenshot the screen")
bind("Mod4+Shift", "4", pmmac("ipc call screenshot selection"), "Screenshot a selection")
bind("Mod4+Shift", "5", pmmac("ipc call screenshot toolbar"), "Screenshot toolbar")
bind("Mod4+Ctrl", "e", pmmac("ipc call emoji toggle"), "Emoji and symbols")
bind("Mod4+Ctrl+Shift", "c", pmmac("dashboard"), "Control Center")
bind("Mod4+Ctrl", "w", pmmac("wallpaper"), "Wallpapers")
bind("Mod4+Ctrl", "s", pmmac("session"), "Session menu")
bind("Mod4+Alt", "l", pmmac("locker"), "Lock the screen")
bind("Mod4+Ctrl", "a", pmmac("ipc call assistant toggle"), "Assistant")
bind("Mod4+Ctrl", "o", pmmac("ipc call overview toggle"), "Overview")

bind("", "XF86AudioRaiseVolume", pmmac("ipc call osd volumeUp"))
bind("", "XF86AudioLowerVolume", pmmac("ipc call osd volumeDown"))
bind("", "XF86AudioMute", pmmac("ipc call osd volumeMuteToggle"))
bind("", "XF86AudioPlay", pmmac("ipc call media playPause"))
bind("", "XF86AudioPause", pmmac("ipc call media playPause"))
bind("", "XF86AudioNext", pmmac("ipc call media next"))
bind("", "XF86AudioPrev", pmmac("ipc call media previous"))
bind("", "XF86MonBrightnessUp", pmmac("ipc call osd brightnessUp"))
bind("", "XF86MonBrightnessDown", pmmac("ipc call osd brightnessDown"))
