# qutebrowser: black/grey/red theme like the rest of the setup (wezterm, quickshell,
# dunst), Iosevka Nerd Font, vertical tabs on the left, no status bar unless
# typing, dark pages. Linked to ~/.config/qutebrowser/config.py by
# install.sh; `:config-source` reloads it.
#
# Keys are qutebrowser's vim defaults plus a few below. The basics:
#   o / O        open (this tab / new tab)        f / F   follow a link (hints)
#   H / L        back / forward                   J / K   next / previous tab
#   d / u        close tab / undo close           /       search in page
#   :            command line                     gi      focus first input
#   gI           pick an input field (hints)      xx      show / hide the tab bar
#   ,m           play the page in mpv
#   ,d           page dark mode on/off            ,p      open the clipboard URL
#   ,f           Iosevka on pages on/off (qutebrowser/fonts.css)
#   ,b           Bitwarden: fill login + password for this site (,u user, ,P
#                password only, ,t 2FA code); the master password is asked
#                once and kept for an hour (see "Bitwarden" below);
#                in the "Authentication required" prompt: Ctrl+Shift+B

import os

config.load_autoconfig(False)  # this file is the only source of settings

# ---- palette (black with grey/red accents, as quickshell/Colors.qml) ----------
base = "#0a0a0a"
surface = "#161616"
overlay = "#1c1c1c"
muted = "#7a7a7a"
subtle = "#9a9a9a"
text = "#d4d4d4"
love = "#e0161e"
gold = "#b89a7a"
rose = "#a8676b"
pine = "#8a4a4e"
foam = "#9a9a9a"
iris = "#c42a30"

# ---- fonts ---------------------------------------------------------------------
c.fonts.default_family = "Iosevka Nerd Font"
c.fonts.default_size = "11pt"
for _family in ("standard", "sans_serif", "serif", "fixed"):
    setattr(c.fonts.web.family, _family, "Iosevka Nerd Font")
# pages that name their own fonts ignore the above: fonts.css puts Iosevka over
# them (icons excepted); ,f turns it off for a page that comes out wrong
_fonts_css = os.path.join(os.path.dirname(os.path.realpath(__file__)), "fonts.css")
c.content.user_stylesheets = [_fonts_css]

# ---- look ----------------------------------------------------------------------
c.tabs.position = "left"
c.tabs.width = "14%"
c.tabs.show = "multiple"
c.tabs.title.format = "{audio}{current_title}"
c.tabs.title.format_pinned = "{audio}"
c.tabs.padding = {"top": 7, "bottom": 7, "left": 10, "right": 10}
c.tabs.indicator.width = 0
c.tabs.favicons.scale = 1.1
c.tabs.last_close = "default-page"
c.tabs.background = True  # middle-click / F open in the background

c.statusbar.show = "in-mode"
c.statusbar.padding = {"top": 5, "bottom": 5, "left": 8, "right": 8}
c.statusbar.widgets = ["keypress", "url", "scroll", "progress"]

c.completion.height = "35%"
c.completion.scrollbar.width = 0
c.completion.shrink = True

c.hints.border = f"1px solid {iris}"
c.hints.padding = {"top": 2, "bottom": 2, "left": 4, "right": 4}
c.hints.radius = 4
c.keyhint.radius = 8
c.prompt.radius = 8
c.downloads.position = "bottom"
c.downloads.remove_finished = 5000
c.scrolling.smooth = True
c.window.title_format = "{perc}{current_title}"

# start / new tab page: blank in the page colour instead of a white flash
c.url.start_pages = ["about:blank"]
c.url.default_page = "about:blank"
c.colors.webpage.bg = base

# ---- dark pages ----------------------------------------------------------------
c.colors.webpage.preferred_color_scheme = "dark"  # sites with their own dark theme
c.colors.webpage.darkmode.enabled = True           # the rest, inverted lightness
c.colors.webpage.darkmode.policy.images = "never"

# ---- privacy / blocking (adblock: pip install adblock, else host lists only) ---
c.content.blocking.method = "both"
c.content.blocking.adblock.lists = [
    "https://easylist.to/easylist/easylist.txt",
    "https://easylist.to/easylist/easyprivacy.txt",
    "https://secure.fanboy.co.nz/fanboy-cookiemonster.txt",
    "https://secure.fanboy.co.nz/fanboy-annoyance.txt",
]
c.content.cookies.accept = "no-3rdparty"
c.content.autoplay = False
c.content.notifications.enabled = "ask"
c.content.geolocation = False

# ---- search engines: ":o g foo" etc., plain words use DEFAULT ------------------
c.url.searchengines = {
    "DEFAULT": "https://duckduckgo.com/?q={}",
    "g": "https://www.google.com/search?q={}",
    "gh": "https://github.com/search?q={}&type=repositories",
    "yt": "https://www.youtube.com/results?search_query={}",
    "w": "https://pl.wikipedia.org/w/index.php?search={}",
    "rs": "https://docs.rs/releases/search?query={}",
    "nix": "https://search.nixos.org/packages?query={}",
    "deb": "https://packages.debian.org/search?keywords={}",
}

# ---- extra keys --------------------------------------------------------------------
config.bind("xx", "config-cycle tabs.show always never")
config.bind("gI", "hint inputs")  # letters on input fields only, like f for links
config.bind(",m", "spawn --detach mpv {url}")
config.bind(",M", "hint links spawn --detach mpv {hint-url}")
config.bind(",d", "config-cycle colors.webpage.darkmode.enabled true false;; reload")
config.bind(",p", "open -t -- {clipboard}")
config.bind(",f", "config-cycle content.user_stylesheets '[\"%s\"]' '[]'" % _fonts_css)
config.bind("<Ctrl-Shift-r>", "config-source")

# ---- Bitwarden --------------------------------------------------------------------
# qutebrowser's own qute-bitwarden userscript (shipped with the package): the
# Bitwarden CLI looks up this site's logins, qs-dmenu (bin/qs-dmenu, drawn by
# quickshell/Dmenu.qml in the same style as the bar) picks one and asks for
# the master password, and the session stays unlocked for an hour in the
# kernel keyring (keyctl). Once: `bw login` in a terminal.
_bw = ("spawn --userscript qute-bitwarden --auto-lock 3600"
       " --dmenu-invocation 'qs-dmenu -p Bitwarden'"
       " --password-prompt-invocation 'qs-dmenu -p Bitwarden --password'")
config.bind(",b", _bw)
config.bind(",u", _bw + " --username-only")
config.bind(",P", _bw + " --password-only")
config.bind(",t", _bw + " --totp-only")
# the browser's own "Authentication required" prompt (Apache Basic auth)
# belongs to no page, so ,b cannot type into it: Ctrl+Shift+B while it is
# open fills it from Bitwarden (bin/qute-bitwarden-auth, which explains the
# prompt-yank: the page has no URL yet while it waits for the login)
config.bind("<Ctrl-Shift-b>", "prompt-yank --sel;; spawn qute-bitwarden-auth", mode="prompt")

# ---- colours -------------------------------------------------------------------
cl = c.colors
cl.completion.fg = text
cl.completion.odd.bg = surface
cl.completion.even.bg = surface
cl.completion.category.fg = iris
cl.completion.category.bg = base
cl.completion.category.border.top = base
cl.completion.category.border.bottom = base
cl.completion.item.selected.fg = base
cl.completion.item.selected.bg = iris
cl.completion.item.selected.border.top = iris
cl.completion.item.selected.border.bottom = iris
cl.completion.item.selected.match.fg = love
cl.completion.match.fg = gold
cl.completion.scrollbar.fg = muted
cl.completion.scrollbar.bg = surface

cl.contextmenu.menu.bg = surface
cl.contextmenu.menu.fg = text
cl.contextmenu.selected.bg = overlay
cl.contextmenu.selected.fg = text
cl.contextmenu.disabled.bg = surface
cl.contextmenu.disabled.fg = muted

cl.downloads.bar.bg = base
cl.downloads.start.fg = base
cl.downloads.start.bg = pine
cl.downloads.stop.fg = base
cl.downloads.stop.bg = foam
cl.downloads.error.fg = love

cl.hints.fg = base
cl.hints.bg = iris
cl.hints.match.fg = love
cl.keyhint.fg = text
cl.keyhint.suffix.fg = gold
cl.keyhint.bg = surface

cl.messages.error.fg = base
cl.messages.error.bg = love
cl.messages.error.border = love
cl.messages.warning.fg = base
cl.messages.warning.bg = gold
cl.messages.warning.border = gold
cl.messages.info.fg = text
cl.messages.info.bg = surface
cl.messages.info.border = surface

cl.prompts.fg = text
cl.prompts.bg = surface
cl.prompts.border = f"1px solid {overlay}"
cl.prompts.selected.fg = base
cl.prompts.selected.bg = iris

cl.statusbar.normal.fg = subtle
cl.statusbar.normal.bg = base
cl.statusbar.insert.fg = base
cl.statusbar.insert.bg = foam
cl.statusbar.passthrough.fg = base
cl.statusbar.passthrough.bg = gold
cl.statusbar.private.fg = base
cl.statusbar.private.bg = muted
cl.statusbar.command.fg = text
cl.statusbar.command.bg = surface
cl.statusbar.command.private.fg = text
cl.statusbar.command.private.bg = surface
cl.statusbar.caret.fg = base
cl.statusbar.caret.bg = rose
cl.statusbar.caret.selection.fg = base
cl.statusbar.caret.selection.bg = rose
cl.statusbar.progress.bg = iris
cl.statusbar.url.fg = text
cl.statusbar.url.success.http.fg = subtle
cl.statusbar.url.success.https.fg = foam
cl.statusbar.url.error.fg = love
cl.statusbar.url.warn.fg = gold
cl.statusbar.url.hover.fg = iris

cl.tabs.bar.bg = base
cl.tabs.odd.fg = subtle
cl.tabs.odd.bg = base
cl.tabs.even.fg = subtle
cl.tabs.even.bg = base
cl.tabs.selected.odd.fg = text
cl.tabs.selected.odd.bg = overlay
cl.tabs.selected.even.fg = text
cl.tabs.selected.even.bg = overlay
cl.tabs.pinned.odd.fg = iris
cl.tabs.pinned.odd.bg = base
cl.tabs.pinned.even.fg = iris
cl.tabs.pinned.even.bg = base
cl.tabs.pinned.selected.odd.fg = text
cl.tabs.pinned.selected.odd.bg = overlay
cl.tabs.pinned.selected.even.fg = text
cl.tabs.pinned.selected.even.bg = overlay
cl.tabs.indicator.start = pine
cl.tabs.indicator.stop = foam
cl.tabs.indicator.error = love
