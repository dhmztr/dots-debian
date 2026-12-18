import QtQuick
import Quickshell.Io

// niri backend for WmState: one long-lived `niri msg -j event-stream` (niri
// sends the full workspace/window lists first, then incremental events), plus
// the action verbs WmState exposes. Nothing outside WmState should instantiate
// this; nothing in here knows about the widgets.
//
// niri's three workspace flags map straight onto the layer's (see WmState):
//   output      the output the workspace belongs to
//   is_active   the one workspace that output is showing  -> visible
//   is_focused  the single workspace holding focus         -> focused
// Its workspaces are dynamic too — numbered 1..N per output with an empty one
// always at the end — so `idx` is a position, never a fixed slot.
QtObject {
    id: backend

    property bool active: false

    // ---- normalised model (see WmState for the contract) ---------------------
    // niri tiles scrollable columns, and each window carries
    // layout.pos_in_scrolling_layout = [column, row] (1-based) plus its
    // tile_size, which is enough to rebuild the columns here. Floating windows
    // have no position and appear in `windows` only.
    readonly property string layoutMode: "scroll"
    readonly property var outputs: []
    readonly property string focusedOutput: {
        for (const w of backend._raw) if (w.is_focused) return w.output || ""
        return ""
    }

    // niri Workspace objects, enriched with windows / apps / neutral `focused`
    readonly property var workspaces: {
        const rev = backend._windowRev            // re-derive whenever windows move
        if (rev < 0) return []                    // (keeps that dependency explicit)
        const names = {}
        for (const ws of backend._raw) names[ws.id] = ws.name || String(ws.idx)
        const byWs = {}
        for (const id in backend.windows) {
            const w = backend.windows[id]
            const k = w.workspace_id
            if (byWs[k] === undefined) byWs[k] = []
            byWs[k].push(w)
        }
        return backend._raw.map(ws => {
            const name = names[ws.id] || ""
            const raw = (byWs[ws.id] || []).slice().sort((a, b) => a.id - b.id)
            const wins = raw.map(w => backend._rec(w, name))
            const out = {}
            for (const k in ws) out[k] = ws[k]
            out.focused = !!ws.is_focused   // holds input focus (one, globally)
            out.visible = !!ws.is_active    // shown on its own output (one each)
            out.name = name                 // niri leaves unnamed workspaces null
            out.layout = "scroll"
            out.scroll = true               // niri only tiles scrolling columns
            out.windows = wins
            out.apps = wins.map(w => w.app_id)
            out.columns = backend._columns(raw, name)
            return out
        })
    }

    // id -> niri Window; mutated in place, _windowRev is what bindings watch
    property var windows: ({})
    property var focusedWindow: null

    property var _raw: []
    property var _focusedId: null
    property int _windowRev: 0

    function _rec(w, wsName) {
        return { id: w.id, app_id: w.app_id || "", title: w.title || "", workspace: wsName }
    }
    // niri windows -> columns, from layout.pos_in_scrolling_layout = [col, row]
    function _columns(raw, wsName) {
        const byCol = {}
        for (const w of raw) {
            const pos = w.layout ? w.layout.pos_in_scrolling_layout : null
            if (!pos) continue                       // floating: in no column
            const c = pos[0]
            if (byCol[c] === undefined) byCol[c] = []
            byCol[c].push(w)
        }
        const keys = Object.keys(byCol).map(k => parseInt(k, 10)).sort((a, b) => a - b)
        let total = 0
        for (const c of keys) {
            const t = byCol[c][0].layout ? byCol[c][0].layout.tile_size : null
            total += t ? t[0] : 0
        }
        return keys.map(c => {
            const group = byCol[c].slice().sort((a, b) =>
                a.layout.pos_in_scrolling_layout[1] - b.layout.pos_in_scrolling_layout[1])
            const t = group[0].layout ? group[0].layout.tile_size : null
            return {
                id: c,
                width_frac: (total > 0 && t) ? t[0] / total : 0,
                focused: group.some(w => w.id === backend._focusedId),
                windows: group.map(w => backend._rec(w, wsName))
            }
        })
    }

    // workspaces that BELONG to that output (what it shows is `visible`)
    function workspacesFor(output) {
        return output ? backend.workspaces.filter(w => w.output === output) : backend.workspaces
    }

    // ---- actions --------------------------------------------------------------
    // `focus-workspace <index>` counts on the FOCUSED output, so reaching one
    // that belongs to another output means focusing that output first. Both go
    // down one shell so the second cannot overtake the first.
    function focusWorkspace(ws) {
        if (!ws) return
        const out = ws.output || ""
        if (out !== "" && out !== backend.focusedOutput)
            backend._run(["sh", "-c",
                          "niri msg action focus-monitor \"$1\" && niri msg action focus-workspace \"$2\"",
                          "_", out, String(ws.idx)])
        else
            backend._run(["niri", "msg", "action", "focus-workspace", String(ws.idx)])
    }
    function cycleWorkspace(next) {
        backend._run(["niri", "msg", "action", next ? "focus-workspace-down" : "focus-workspace-up"])
    }
    function focusWindow(win) {
        if (win && win.id !== undefined && win.id !== null)
            backend._run(["niri", "msg", "action", "focus-window", "--id", String(win.id)])
    }
    function command(line) {
        if (line) backend._run(["niri", "msg", "action"].concat(String(line).split(" ")))
    }
    function _run(argv) {
        backend._action.command = argv
        backend._action.running = false
        backend._action.running = true
    }
    readonly property Process _action: Process { running: false }

    // ---- event stream ---------------------------------------------------------
    function _bump() { backend._windowRev = backend._windowRev + 1 }

    function _setFocused(id) {
        backend._focusedId = (id === undefined) ? null : id
        const w = backend._focusedId !== null ? (backend.windows[backend._focusedId] || null) : null
        if (!w) { backend.focusedWindow = null; return }
        const ws = backend._raw.find(x => x.id === w.workspace_id)
        backend.focusedWindow = backend._rec(w, ws ? (ws.name || String(ws.idx)) : "")
    }

    function _handle(line) {
        let ev
        try { ev = JSON.parse(line) } catch (e) { return }

        if (ev.WorkspacesChanged) {
            backend._raw = ev.WorkspacesChanged.workspaces || []
        } else if (ev.WorkspaceActivated) {
            const id = ev.WorkspaceActivated.id
            const focused = ev.WorkspaceActivated.focused
            const target = backend._raw.find(w => w.id === id)
            if (!target) return
            backend._raw = backend._raw.map(w => {
                const n = {}
                for (const k in w) n[k] = w[k]
                if (w.output === target.output) n.is_active = w.id === id
                if (focused) n.is_focused = w.id === id
                return n
            })
        } else if (ev.WindowsChanged) {
            const m = {}
            let fid = null
            for (const w of ev.WindowsChanged.windows || []) {
                w.recency = w.focus_timestamp || 0   // see WmState's `win` contract
                m[w.id] = w
                if (w.is_focused) fid = w.id
            }
            backend.windows = m
            backend._setFocused(fid)
            backend._bump()
        } else if (ev.WindowOpenedOrChanged) {
            const w = ev.WindowOpenedOrChanged.window
            w.recency = w.focus_timestamp || 0   // see WmState's `win` contract
            backend.windows[w.id] = w
            if (w.is_focused || backend._focusedId === w.id) backend._setFocused(w.id)
            backend._bump()
        } else if (ev.WindowClosed) {
            const id = ev.WindowClosed.id
            delete backend.windows[id]
            if (backend._focusedId === id) backend._setFocused(null)
            backend._bump()
        } else if (ev.WindowFocusChanged) {
            backend._setFocused(ev.WindowFocusChanged.id)
            // Bump here too. The map is untouched, but which column holds focus
            // is derived from it, and this is the event that fires on an
            // ordinary focus move between columns - the common case. Without
            // the bump the revision never changes and the strip freezes on
            // whichever column happened to be lit first.
            backend._bump()
        }
    }

    readonly property Process _stream: Process {
        command: ["niri", "msg", "-j", "event-stream"]
        running: backend.active
        stdout: SplitParser { onRead: line => backend._handle(line) }
        // niri restarted / socket hiccup: reconnect (stream resends full state)
        onExited: if (backend.active) backend._reconnect.start()
    }
    readonly property Timer _reconnect: Timer {
        interval: 1000
        onTriggered: if (backend.active) backend._stream.running = true
    }
}
