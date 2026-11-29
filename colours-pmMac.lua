-- pmMac window look for spitfire, the counterpart of colours-pmMac.kdl:
-- rounded windows, soft macOS-like shadows, a hairline glass border
-- instead of a colored focus border, shadows under pmMac's own panels, and
-- the blur behind them.
--
-- Load it after your own layout settings, for example right after
-- spitfire-pmmac.lua. Settings written after it still win.
--
--   dofile("/usr/share/quickshell/pmmac/colours-pmMac.lua")

spitfire.gaps = { inner = 12, outer = 12 }

-- A 1 px light edge, like the outline of pmMac's glass panels, and
-- rounded corners for every window.
spitfire.border = { width = 1, active = "#ffffff40", inactive = "#ffffff17", radius = 12 }

-- macOS marks the active window with its shadow; floating windows sit
-- above the others, so they get a deeper one. pmMac's popups and OSD get
-- one too.
spitfire.shadow = {
  enable = true,
  softness = 40,
  spread = 2,
  offset = { x = 0, y = 14 },
  color = "#0000006b",
  inactive = "#00000038",
  floating = { softness = 55, offset = { x = 0, y = 20 }, color = "#00000080" },
  layers = {
    { namespace = "pmmac-popup", radius = 28, softness = 30, spread = 0,
      offset = { x = 0, y = 10 }, color = "#00000059" },
    { namespace = "pmmac-osd", radius = 20, softness = 24, spread = 0,
      offset = { x = 0, y = 8 }, color = "#0000004d" },
  },
}

-- The frosted glass behind pmMac's bar, dock and panels.
spitfire.blur = { radius = 30 }

-- Terminals set to be translucent show what's behind them, as on Niri:
-- spitfire paints an opaque fill behind other windows (needs spitfire
-- 0.9.1 or newer; older versions ignore this).
for _, app_id in ipairs({ "Alacritty", "kitty", "foot", "com.mitchellh.ghostty",
    "org.wezfurlong.wezterm" }) do
  spitfire.rule({ app_id = app_id, backdrop = false })
end
