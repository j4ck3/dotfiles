-- Games open silently on workspace "g" (Super+G) via the window rule below; focus stays put.
-- Super+Shift+G moves stray game windows to a free workspace >= 16 (game-move-active).
-- Match: class steam_app_*, cs2, gamescope. Extend game-lib.sh for more.

-- FPS: must be Hyprland exclusive fullscreen ALONE on the workspace.
-- Floating / 16:9-grouped with Steam → compositor taxes every frame → stutters.
--
-- Aspect (no ultrawide FOV): fullscreen gamescope, pillarbox via -S integer
-- (black bars). Do not float a smaller window — that path is what killed FPS.
-- Requires general:allow_tearing = true (looknfeel.lua) for `immediate`.

local GAME_CLASS = "^(cs2|gamescope(-wl)?|steam_app_.*)$"

hl.window_rule({
  name = "game-perf",
  match = { class = GAME_CLASS },

  -- Open on the Super+G workspace without switching to it or taking focus:
  -- `silent` keeps the current workspace, suppressed activate stops the game
  -- (or gamescope) from yanking focus once it maps. Super+G to go play.
  workspace = "name:g silent",
  focus_on_activate = false,
  suppress_event = "activate activatefocus",
  fullscreen = true,
  no_anim = true,
  no_shadow = true,
  opaque = true,
  immediate = true,
  content = "game",
  tag = "+game",
})

hl.window_rule({
  name = "game-tag-perf",
  match = { tag = "game" },

  fullscreen = true,
  no_anim = true,
  no_shadow = true,
  opaque = true,
  immediate = true,
  content = "game",
})

-- Mouse sometimes dead after switching to the game: gamescope only re-grabs the
-- pointer (--force-grab-cursor) once the cursor is inside its surface again.
-- cursor.warp_on_change_workspace is off and hide_on_key_press hides the cursor
-- after the Super+G press, so the pointer can stay outside / unentered.
-- On focusing a game, warp the cursor to the window centre so the surface gets
-- pointer enter and gamescope re-locks it.
local function is_game(win)
  if not win or not win.class then
    return false
  end
  return win.class:match("^cs2$") or win.class:match("^gamescope") or win.class:match("^steam_app_")
end

hl.on("window.active", function(win)
  if not is_game(win) then
    return
  end
  local at, size = win.at, win.size
  if type(at) ~= "table" or type(size) ~= "table" then
    return
  end
  local x = (at.x or at[1]) + (size.x or size[1]) / 2
  local y = (at.y or at[2]) + (size.y or size[2]) / 2
  hl.dispatch(hl.dsp.cursor.move({ x = x, y = y }))
end)

-- Steam launch options (Properties → Launch Options):
-- -f exclusive. -W/-H = panel. -w/-h = play res. -S integer = black-bar pillarbox.
--   gamemoderun gamescope -f -w 2560 -h 1440 -W 3440 -H 1440 -r 240 -S integer -F nearest -b --force-grab-cursor --force-windows-fullscreen --immediate-flips -- %command% -novid +fps_max 260
-- Tighter: -w 1920 -h 1440
