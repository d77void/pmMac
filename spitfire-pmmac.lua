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

spitfire.bind("Mod4+Ctrl", "space", pmmac("launcher"))
spitfire.bind("Mod4+Ctrl", "g", pmmac("ipc call launchpad toggle"))
spitfire.bind("", "XF86LaunchA", pmmac("ipc call launchpad toggle"))
spitfire.bind("Mod4+Ctrl", "n", pmmac("ipc call notifications toggle"))
-- macOS screenshot keys: whole screen, a selection, and the toolbar.
spitfire.bind("Mod4+Shift", "3", pmmac("ipc call screenshot screen"))
spitfire.bind("Mod4+Shift", "4", pmmac("ipc call screenshot selection"))
spitfire.bind("Mod4+Shift", "5", pmmac("ipc call screenshot toolbar"))
spitfire.bind("Mod4+Ctrl", "e", pmmac("ipc call emoji toggle"))
spitfire.bind("Mod4+Ctrl+Shift", "c", pmmac("dashboard"))
spitfire.bind("Mod4+Ctrl", "w", pmmac("wallpaper"))
spitfire.bind("Mod4+Ctrl", "s", pmmac("session"))
spitfire.bind("Mod4+Alt", "l", pmmac("locker"))
spitfire.bind("Mod4+Ctrl", "a", pmmac("ipc call assistant toggle"))
spitfire.bind("Mod4+Ctrl", "o", pmmac("ipc call overview toggle"))

spitfire.bind("", "XF86AudioRaiseVolume", pmmac("ipc call osd volumeUp"))
spitfire.bind("", "XF86AudioLowerVolume", pmmac("ipc call osd volumeDown"))
spitfire.bind("", "XF86AudioMute", pmmac("ipc call osd volumeMuteToggle"))
spitfire.bind("", "XF86AudioPlay", pmmac("ipc call media playPause"))
spitfire.bind("", "XF86AudioPause", pmmac("ipc call media playPause"))
spitfire.bind("", "XF86AudioNext", pmmac("ipc call media next"))
spitfire.bind("", "XF86AudioPrev", pmmac("ipc call media previous"))
spitfire.bind("", "XF86MonBrightnessUp", pmmac("ipc call osd brightnessUp"))
spitfire.bind("", "XF86MonBrightnessDown", pmmac("ipc call osd brightnessDown"))
