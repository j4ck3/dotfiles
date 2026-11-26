-- ASUS PG32UCWM on the RX 7900 XTX. The EDID preferred mode is only 60 Hz,
-- so select the advertised mode explicitly.
--
-- The panel has two modes, switched on the monitor (Dual Mode):
--   4K mode:    3840x2160 @ 240 Hz, scale 1.5 -> 2560x1440 logical desktop
--   1080p mode: 1920x1080 @ 480 Hz, scale 1   -> 1920x1080 logical desktop
-- In 1080p mode the 4K rule used to fall back to 1080p@240 at scale 1.5, which
-- left a 1280x720 desktop, a scaled (non-scanout) game window and no 480 Hz.
-- pick_mode() reads the modes the panel currently offers and applies the
-- matching profile. It runs at config load and again when the monitor
-- reconnects after a Dual Mode switch.
hl.env("GDK_SCALE", "1")

-- Keep XWayland pixels sharp. Steam no longer reads STEAM_FORCE_DESKTOPUI_SCALING
-- or -forcedesktopscaling; set Steam > Settings > Accessibility > UI Scale instead.
hl.config({ xwayland = { force_zero_scaling = true } })

local PANEL = "ASUSTek COMPUTER INC PG32UCWM"

local PROFILE_4K = { mode = "3840x2160@240.02", scale = 1.5 }
local PROFILE_1080 = { mode = "1920x1080@480.08", scale = 1 }

local function panel_offers_4k()
  for _, m in ipairs(hl.get_monitors() or {}) do
    if m.description and m.description:find(PANEL, 1, true) then
      if type(m.available_modes) ~= "table" then
        return true
      end
      for _, mode in ipairs(m.available_modes) do
        if type(mode) == "table" and mode.width == 3840 then
          return true
        end
      end
      return false
    end
  end
  -- Panel not enumerated yet (early startup): keep the 4K default.
  return true
end

local function apply_panel_profile()
  local p = panel_offers_4k() and PROFILE_4K or PROFILE_1080
  hl.monitor({
    output = "desc:" .. PANEL,
    mode = p.mode,
    position = "0x0",
    scale = p.scale,
    bitdepth = 8,
    cm = "srgb",
    vrr = 0,
  })
end

apply_panel_profile()

hl.on("monitor.added", function()
  apply_panel_profile()
end)

-- Use this display profile after a connector change. Other displays retain
-- their preferred mode and automatic positioning instead of old LG modes.
hl.monitor({
  output = "",
  mode = "preferred",
  position = "auto",
  scale = 1,
})
