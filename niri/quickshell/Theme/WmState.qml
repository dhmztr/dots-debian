pragma Singleton
import QtQuick
import "."

// The compositor state layer: one stable API over niri's IPC.
//
// Widgets talk to this singleton and never to niri directly; the transport and
// niri's own record shapes live in `Theme/WmNiri.qml` behind it, and
// `Theme/NiriState.qml` is a deprecated alias onto this one.
//
// Three things a workspace can be, and they are NOT the same thing:
//   owned by an output   `output` — the output it belongs to. Workspaces are
//                        per output and `workspacesFor(output)` lists them.
//   visible on it        `visible` — the one workspace its owner is showing
//                        right now. One per output. niri calls it is_active.
//   focused              `focused` — the single workspace holding input focus,
//                        across every output. Always also visible.
// The count is dynamic: workspaces are numbered 1..N on their output, an empty
// one always waits at the end and spare empties are dropped, so N changes as
// windows come and go and nothing may assume a fixed row. Names are per output,
// so "1" on one output and "1" on another are different workspaces: match a
// name only within its owner.
//
// API:
//   backend        "niri"
//   workspaces     [{ id, idx, name, output, visible, focused, scroll, layout,
//                     is_active, is_focused,      // niri's names for the above
//                     apps: [app_id], windows: [win], columns: [col] }]
//   windows        id -> win  (every window niri reports)
//   focusedWindow  win | null
//   focusedOutput  connector name of the output holding focus, "" if unknown
//   columns        the focused workspace's columns ([] when it reports no
//                  column grouping)
//   layoutMode     "scroll" — how the FOCUSED workspace tiles
//   outputs        [{ id, name, x, y, w, h, ws, layout }] — empty here;
//                  consumers that need output geometry query `niri msg`
//   win            { id, app_id, title, workspace, recency }  — recency ranks
//                  windows by how recently each held focus (higher is more
//                  recent), filled from niri's own focus_timestamp
//   col            { id, width_frac, focused, windows: [win] }
//
//   workspacesFor(output)     the workspaces that BELONG to that output
//   visibleWorkspace(output)  the one it is SHOWING, null if it shows none
//   focusWorkspace(ws)        show that workspace
//   focusWindow(win)          focus that window (its workspace follows)
//   cycleWorkspace(next)      step one workspace (true = forward)
//   command(line)             raw action line, for the rare niri-specific case
//                             ("layout next", "float", ...)
QtObject {
    id: root

    readonly property string backend: "niri"

    readonly property WmNiri _wm: WmNiri { active: true }

    readonly property var workspaces: root._wm.workspaces
    readonly property var windows: root._wm.windows
    readonly property var focusedWindow: root._wm.focusedWindow
    readonly property string focusedOutput: root._wm.focusedOutput
    readonly property string layoutMode: root._wm.layoutMode
    readonly property var outputs: root._wm.outputs

    readonly property var focusedWorkspace: {
        for (const w of root.workspaces) if (w.focused) return w
        return null
    }
    readonly property var columns: root.focusedWorkspace ? (root.focusedWorkspace.columns || []) : []

    function workspacesFor(output) { return root._wm.workspacesFor(output) }
    // the workspace that output is showing right now (null if it shows none)
    function visibleWorkspace(output) {
        for (const w of root.workspacesFor(output)) if (w.visible) return w
        return null
    }
    function focusWorkspace(ws)    { root._wm.focusWorkspace(ws) }
    function focusWindow(win)      { root._wm.focusWindow(win) }
    function cycleWorkspace(next)  { root._wm.cycleWorkspace(next) }
    function command(line)         { root._wm.command(line) }
}
