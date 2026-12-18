.pragma library

// Parser for niri's `binds { ... }` block (config.kdl), for the key overview.
//
// Sections come from header comments:   // ── Launch apps ─────
// A bind is   KEY+COMBO  [props...]  { action; }   (the action may span
// lines). The description is hotkey-overlay-title="..."; binds without one
// (or =null, which niri hides from its own overlay) get a generated title.
// Binds with the same title are merged into one entry with alternative keys,
// and runs like MOD+1..MOD+9 -> "focus-workspace 1..9" collapse to MOD+1…9.

var KEY_TITLES = {
    "xf86audioraisevolume": "Volume up",
    "xf86audiolowervolume": "Volume down",
    "xf86audiomute": "Mute",
    "xf86audiomicmute": "Mute microphone",
    "xf86audioplay": "Play / pause",
    "xf86audionext": "Next track",
    "xf86audioprev": "Previous track",
    "xf86monbrightnessup": "Brightness up",
    "xf86monbrightnessdown": "Brightness down",
    "xf86touchpadtoggle": "Toggle touchpad"
}

function capitalize(s) {
    return s.length ? s.charAt(0).toUpperCase() + s.slice(1) : s
}

// "focus-workspace-down;" -> "Focus workspace down",
// spawn "playerctl" "next" -> "Run playerctl next"
function titleFromAction(action) {
    var first = action.split(";")[0].trim()
    var m = first.match(/^(spawn(?:-sh)?)\s+(.*)$/)
    if (m) {
        var args = []
        var re = /"((?:[^"\\]|\\.)*)"/g, a
        while ((a = re.exec(m[2])) !== null) args.push(a[1].replace(/\\"/g, "\""))
        var cmd = args.join(" ")
        return "Run " + (cmd.length > 48 ? cmd.slice(0, 47) + "…" : cmd)
    }
    var words = first.replace(/"/g, "").split(/\s+/)
    words[0] = words[0].replace(/-/g, " ")
    return capitalize(words.join(" "))
}

function parseTitle(props) {
    var m = props.match(/hotkey-overlay-title=(null|"((?:[^"\\]|\\.)*)")/)
    if (!m) return { title: "", hidden: false }
    if (m[1] === "null") return { title: "", hidden: true }
    return { title: m[2].replace(/\\"/g, "\""), hidden: false }
}

// -> [{ name, entries: [{ keys: [combo, ...], title, action }] }]
function parse(text) {
    var lines = text.split("\n")
    var start = -1
    for (var i = 0; i < lines.length; i++)
        if (/^\s*binds\s*\{\s*$/.test(lines[i])) { start = i; break }
    if (start < 0) return []

    var sections = []
    var current = { name: "Other", entries: [] }
    sections.push(current)
    var raw = []   // binds in order, with their section

    var depth = 1
    var pending = null   // bind whose action block is still open
    for (i = start + 1; i < lines.length && depth > 0; i++) {
        var line = lines[i]
        var trimmed = line.trim()
        if (pending) {
            pending.action += " " + trimmed.replace(/\}\s*$/, "")
            if (/\}\s*$/.test(trimmed)) { raw.push(pending); pending = null }
            continue
        }
        if (trimmed === "}") { depth--; continue }
        var h = trimmed.match(/^\/\/\s*[─—-]{2,}\s*(.+?)\s*[─—-]*\s*$/)
        if (h) {
            current = { name: h[1], entries: [] }
            sections.push(current)
            continue
        }
        if (trimmed === "" || trimmed.indexOf("//") === 0) continue
        var b = trimmed.match(/^([A-Za-z0-9_]+(?:\+[A-Za-z0-9_]+)*)\s*(.*?)\{(.*)$/)
        if (!b) continue
        var t = parseTitle(b[2])
        var bind = { key: b[1], title: t.title, hidden: t.hidden, action: "", section: current }
        var rest = b[3]
        if (/\}\s*$/.test(rest)) {
            bind.action = rest.replace(/\}\s*$/, "").trim()
            raw.push(bind)
        } else {
            bind.action = rest.trim()
            pending = bind
        }
    }

    // collapse KEY+N binds whose action ends in the same N into one KEY+1…9
    var used = {}
    var digitRe = /^(.*\+)(\d)$/
    for (i = 0; i < raw.length; i++) {
        var r = raw[i]
        var dm = r.key.match(digitRe)
        if (!dm || used[i]) continue
        var actM = r.action.match(/^(.*?)(\d)\s*;?\s*$/)
        if (!actM || actM[2] !== dm[2]) continue
        var group = [i], digits = [dm[2]]
        for (var j = i + 1; j < raw.length; j++) {
            var o = raw[j], om = o.key.match(digitRe)
            if (!om || om[1] !== dm[1] || o.section !== r.section) continue
            var oa = o.action.match(/^(.*?)(\d)\s*;?\s*$/)
            if (oa && oa[1] === actM[1] && oa[2] === om[2]) { group.push(j); digits.push(om[2]) }
        }
        if (group.length < 3) continue
        digits.sort()
        for (j = 1; j < group.length; j++) used[group[j]] = true
        r.key = dm[1] + digits[0] + "…" + digits[digits.length - 1]
        r.action = actM[1].trim() + " " + digits[0] + "–" + digits[digits.length - 1]
        r.title = r.title || titleFromAction(r.action)
    }

    for (i = 0; i < raw.length; i++) {
        if (used[i]) continue
        r = raw[i]
        var title = r.title || KEY_TITLES[r.key.toLowerCase()] || titleFromAction(r.action)
        var entries = r.section.entries
        var same = null
        for (j = 0; j < entries.length; j++) if (entries[j].title === title) { same = entries[j]; break }
        if (same) same.keys.push(r.key)
        else entries.push({ keys: [r.key], title: title, action: r.action })
    }
    return sections.filter(function (s) { return s.entries.length > 0 })
}

// Extra section from "help:" comments in another config file, e.g. wezterm.lua:
//   -- help: alt+v / alt+s | Split side by side / one above the other
// (any comment marker before "help:"; keys separated by " / ")
function parseHelpComments(text, name) {
    var entries = []
    var lines = text.split("\n")
    for (var i = 0; i < lines.length; i++) {
        var m = lines[i].match(/^\s*(?:--|\/\/|#|;)\s*help:\s*(.+?)\s+\|\s+(.+?)\s*$/)
        if (!m) continue
        entries.push({ keys: m[1].split(/\s+\/\s+/), title: m[2], action: "" })
    }
    return entries.length ? [{ name: name, entries: entries }] : []
}

// "MOD+SHIFT+RETURN" -> ["super", "shift", "⏎"]
var PRETTY = {
    "mod": "super", "super": "super", "shift": "shift", "ctrl": "ctrl", "control": "ctrl",
    "alt": "alt", "return": "⏎", "enter": "⏎", "escape": "esc", "tab": "tab",
    "space": "space", "left": "←", "right": "→", "up": "↑", "down": "↓",
    "home": "home", "end": "end", "bracketleft": "[", "bracketright": "]",
    "period": ".", "comma": ",", "minus": "-", "equal": "=", "slash": "/",
    "grave": "`", "apostrophe": "'", "print": "PrtSc",
    "wheelscrollup": "scroll ↑", "wheelscrolldown": "scroll ↓",
    "wheelscrollleft": "scroll ←", "wheelscrollright": "scroll →"
}
function chips(combo) {
    return combo.split("+").map(function (k) {
        var p = PRETTY[k.toLowerCase()]
        if (p) return p
        if (/^xf86/i.test(k)) return k.slice(4)
        return k.length === 1 ? k.toUpperCase() : k
    })
}
