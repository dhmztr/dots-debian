-- WezTerm - same look as the NixOS ghostty setup, with a static palette
-- instead of wallust. Change the colours in theme/colors.json, here AND in
-- wal/colors-wal.vim (nvim) to keep them in sync (see README "Kolory").
-- WezTerm reloads this file on save.
local wezterm = require 'wezterm'
local config = wezterm.config_builder()

config.font = wezterm.font 'Iosevka Nerd Font'
config.font_size = 12

config.window_background_opacity = 0.9 -- only with a compositor (picom)
-- no title bar and no tab bar at the top (ghostty had neither)
config.window_decorations = 'NONE'
config.enable_tab_bar = false
config.window_padding = { left = 2, right = 2, top = 2, bottom = 2 } -- ghostty default
config.adjust_window_size_when_changing_font_size = false
config.window_close_confirmation = 'NeverPrompt'
config.audible_bell = 'Disabled'
config.check_for_updates = false

config.default_cursor_style = 'SteadyBlock'

-- render colours exactly like ghostty: bold text keeps its colour (ghostty
-- bold-is-bright = false), inactive panes are not dimmed or desaturated
config.bold_brightens_ansi_colors = 'No'
config.inactive_pane_hsb = { hue = 1.0, saturation = 1.0, brightness = 1.0 }
config.foreground_text_hsb = { hue = 1.0, saturation = 1.0, brightness = 1.0 }

-- palette: black with grey/red accents (theme/colors.json)
config.colors = {
  background = '#0a0a0a',
  foreground = '#d4d4d4',
  cursor_bg = '#d4d4d4',
  cursor_fg = '#0a0a0a',
  cursor_border = '#d4d4d4',
  selection_fg = '#f0f0f0',
  selection_bg = '#5a1a1e',
  scrollbar_thumb = '#2a2a2a',
  split = '#4a4a4a',
  ansi = {
    '#1c1c1c', '#e0161e', '#8a9a86', '#b89a7a',
    '#c42a30', '#8a4a4e', '#9a9a9a', '#d4d4d4',
  },
  brights = {
    '#4a4a4a', '#ff3b3f', '#a3b39f', '#d1b391',
    '#d13a3f', '#a8676b', '#b8b8b8', '#f0f0f0',
  },
}

-- file:line[:col] in compiler / test / grep output (src/main.rs:42:7,
-- ./foo.cc:10, /abs/path.py:3) becomes a link: ctrl+click opens it in nvim
-- in a new tab, at that line, relative to the pane's directory.
-- (ctrl+shift+space = quick select: copy hashes, paths, URLs by letter)
config.hyperlink_rules = wezterm.default_hyperlink_rules()
table.insert(config.hyperlink_rules, {
  regex = [[((?:/|\.\.?/)?(?:[\w.+-]+/)*[\w.+-]+\.(?:rs|c|cc|cpp|cxx|h|hh|hpp|m|mm|py|lua|js|jsx|ts|tsx|go|java|kt|hs|qml|toml|json|ya?ml|md|sh|fish|gn|gni|cmake|txt)):(\d+)(?::(\d+))?]],
  format = 'editor://$1:$2:$3',
})

wezterm.on('open-uri', function(window, pane, uri)
  local file, line, col = uri:match '^editor://(.-):(%d+):?(%d*)$'
  if not file then
    return -- not ours: default handling (browser for URLs)
  end
  if not file:match '^/' then
    local cwd = pane:get_current_working_dir()
    local dir = cwd and (cwd.file_path or tostring(cwd):gsub('^file://[^/]*', ''))
    if dir then
      file = dir .. '/' .. file
    end
  end
  window:perform_action(
    wezterm.action.SpawnCommandInNewTab {
      args = { 'nvim', '+call cursor(' .. line .. ',' .. (col ~= '' and col or '1') .. ')', file },
    },
    pane
  )
  return false
end)

-- Panes like tmux, without a prefix: alt + one letter.
--   alt+v / alt+s     split left|right / top|bottom (vim's :vsplit / :split)
--   alt+h/j/k/l       focus the pane in that direction
--   alt+shift+h/j/k/l resize it
--   alt+z zoom (toggle), alt+x close
-- (takes these alt keys from programs in the terminal, e.g. fish's alt+h/l/s)
-- Listed in the key overview (super+s, quickshell/Help.qml); keep both in sync.
local act = wezterm.action
config.keys = config.keys or {}
for k, d in pairs({ h = "Left", j = "Down", k = "Up", l = "Right" }) do
  table.insert(config.keys, { key = k, mods = "ALT", action = act.ActivatePaneDirection(d) })
  table.insert(config.keys, { key = k, mods = "ALT|SHIFT", action = act.AdjustPaneSize({ d, 5 }) })
end
table.insert(config.keys, { key = "v", mods = "ALT", action = act.SplitHorizontal({ domain = "CurrentPaneDomain" }) })
table.insert(config.keys, { key = "s", mods = "ALT", action = act.SplitVertical({ domain = "CurrentPaneDomain" }) })
table.insert(config.keys, { key = "z", mods = "ALT", action = act.TogglePaneZoomState })
table.insert(config.keys, { key = "x", mods = "ALT", action = act.CloseCurrentPane({ confirm = false }) })

return config
