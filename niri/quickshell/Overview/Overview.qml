pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../Theme"

// Overview: every workspace that BELONGS to the focused output at once, with
// its columns and window titles. One card is marked as the workspace the output
// is showing, and the focused one is marked harder. The card count follows the
// compositor, which adds and drops workspaces as windows come and go.
// Click a window to focus it, click a workspace to show it, Esc or a click
// outside closes. Opened by a FIFO poke, the same scheme as Help / Launcher /
// QuickRun / FileManager:
//   echo x > $XDG_RUNTIME_DIR/qs-overview
// Everything it draws comes from WmState: niri's scrolling columns render as
// columns with the focused one marked, and a layout that reports no columns
// falls back to a flat window list per workspace.
PanelWindow {
    id: root
    visible: false
    color: "transparent"

    screen: {
        const out = WmState.focusedOutput
        for (const s of Quickshell.screens) if (s.name === out) return s
        return Quickshell.screens[0]
    }

    anchors { left: true; right: true; top: true; bottom: true }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    WlrLayershell.exclusiveZone: -1
    WlrLayershell.namespace: "qs-overview"

    readonly property var workspaces: WmState.workspacesFor(WmState.focusedOutput)

    function iconFor(appId) {
        if (!appId) return ""
        const last = appId.split(".").pop().toLowerCase()
        for (const name of [appId, appId.toLowerCase(), last]) {
            const p = Quickshell.iconPath(name, true)
            if (p) return p
        }
        return ""
    }
    function shortId(appId) {
        return appId && appId.includes(".") ? appId.split(".").pop() : (appId || "")
    }
    function accentAlpha(a) { return Qt.rgba(Colors.color4.r, Colors.color4.g, Colors.color4.b, a) }

    function activateWorkspace(ws) { WmState.focusWorkspace(ws); root.visible = false }
    function activateWindow(win, ws) {
        if (win && win.id !== undefined && win.id !== null) WmState.focusWindow(win)
        else WmState.focusWorkspace(ws)
        root.visible = false
    }

    // ---- trigger (same FIFO scheme as Help) -----------------------------------
    readonly property string _fifoPath: Quickshell.env("XDG_RUNTIME_DIR") + "/qs-overview"
    readonly property Process _setup: Process {
        command: ["sh", "-c", "rm -f \"$1\"; mkfifo \"$1\"", "_", root._fifoPath]
        running: true
        stdout: StdioCollector { onStreamFinished: root._reader.running = true }
    }
    readonly property Process _reader: Process {
        running: false
        command: ["sh", "-c", "read -r line < \"$1\"", "_", root._fifoPath]
        stdout: StdioCollector {
            onStreamFinished: {
                root.visible = !root.visible
                root._reader.running = false
                root._reader.running = true
            }
        }
    }

    onVisibleChanged: {
        if (visible) {
            flick.contentY = 0
            keys.forceActiveFocus()
            card.opacity = 0; card.scale = 0.97
            appear.restart()
        }
    }
    ParallelAnimation {
        id: appear
        NumberAnimation { target: card; property: "opacity"; to: 1; duration: Space.med; easing.type: Easing.OutCubic }
        NumberAnimation { target: card; property: "scale"; to: 1; duration: Space.slow; easing.type: Easing.OutCubic }
    }

    // dim backdrop; a click outside the card closes
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(Colors.background.r, Colors.background.g, Colors.background.b, 0.7)
        MouseArea { anchors.fill: parent; onClicked: root.visible = false }
    }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: e => { root.visible = false; e.accepted = true }
        Keys.onPressed: e => {
            if (e.key === Qt.Key_Q) { root.visible = false; e.accepted = true }
        }
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(parent.width - 80, 1500)
        height: Math.min(parent.height - 80, header.height + flow.implicitHeight + 90)
        radius: 18
        color: Colors.background
        border { width: 1; color: root.accentAlpha(0.45) }
        MouseArea { anchors.fill: parent }   // clicks inside do not close

        // ---- header ------------------------------------------------------------
        Item {
            id: header
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: Space.xl }
            height: 40
            Row {
                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                spacing: Space.md
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "\u{F0E72}"
                    font { family: Type.face; pixelSize: Type.xxl }
                    color: Colors.color4
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Overview"
                    font { family: Type.face; pixelSize: Type.xl + 4; bold: true }
                    color: Colors.foreground
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: WmState.backend + " · " + WmState.layoutMode
                           + (WmState.focusedOutput !== "" ? " · " + WmState.focusedOutput : "")
                    font { family: Type.face; pixelSize: Type.sm }
                    color: Colors.muted
                }
            }
        }

        // ---- workspaces ---------------------------------------------------------
        Flickable {
            id: flick
            anchors { top: header.bottom; left: parent.left; right: parent.right; bottom: footer.top
                      topMargin: Space.lg; leftMargin: Space.xl; rightMargin: Space.xl; bottomMargin: Space.sm }
            contentHeight: flow.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Flow {
                id: flow
                width: flick.width
                spacing: Space.md
                readonly property int columns: width > 1200 ? 3 : width > 760 ? 2 : 1
                readonly property real cardWidth: (width - spacing * (columns - 1)) / columns

                Repeater {
                    model: root.workspaces
                    delegate: Rectangle {
                        id: wsCard
                        required property var modelData
                        readonly property var cols: wsCard.modelData.columns || []
                        readonly property var wins: wsCard.modelData.windows || []
                        // holds input focus vs merely on screen: not the same
                        readonly property bool here: !!wsCard.modelData.focused
                        readonly property bool shown: !!wsCard.modelData.visible

                        width: flow.cardWidth
                        implicitHeight: body.implicitHeight + wsHead.height + 3 * Space.md
                        height: implicitHeight
                        radius: 14
                        color: wsCard.here ? root.accentAlpha(0.12) : Qt.lighter(Colors.background, 1.18)
                        border {
                            width: wsCard.here ? 2 : (wsCard.shown ? 1 : 0)
                            color: wsCard.here ? Colors.color4 : root.accentAlpha(0.35)
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.activateWorkspace(wsCard.modelData)
                        }

                        Row {
                            id: wsHead
                            anchors { top: parent.top; left: parent.left; right: parent.right; margins: Space.md }
                            height: 22
                            spacing: Space.sm
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: wsCard.modelData.name || String(wsCard.modelData.idx)
                                font { family: Type.face; pixelSize: Type.lg + 1; bold: wsCard.here }
                                color: wsCard.here ? Colors.color4 : Colors.foreground
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: (wsCard.modelData.layout || "") !== ""
                                text: wsCard.modelData.layout || ""
                                font { family: Type.face; pixelSize: Type.xs }
                                color: Colors.muted
                            }
                            // on screen but not focused: focus is on another
                            // output, or on no window at all
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: wsCard.shown && !wsCard.here
                                text: "on screen"
                                font { family: Type.face; pixelSize: Type.xs }
                                color: Colors.muted
                            }
                        }

                        Column {
                            id: body
                            anchors { top: wsHead.bottom; left: parent.left; right: parent.right
                                      topMargin: Space.sm; leftMargin: Space.md; rightMargin: Space.md }
                            spacing: Space.sm

                            // nothing on this workspace
                            Text {
                                visible: wsCard.cols.length === 0 && wsCard.wins.length === 0
                                text: "empty"
                                font { family: Type.face; pixelSize: Type.sm }
                                color: Colors.muted
                                opacity: 0.7
                            }

                            // columns, when the compositor reports them
                            Row {
                                id: colRow
                                visible: wsCard.cols.length > 0
                                width: body.width
                                spacing: Space.xs
                                readonly property real avail: width - Space.xs * Math.max(0, wsCard.cols.length - 1)
                                Repeater {
                                    model: wsCard.cols
                                    delegate: Rectangle {
                                        id: colBox
                                        required property var modelData
                                        readonly property real frac: colBox.modelData.width_frac > 0
                                            ? colBox.modelData.width_frac : 1 / Math.max(1, wsCard.cols.length)
                                        width: Math.max(44, colRow.avail * colBox.frac)
                                        implicitHeight: colStack.implicitHeight + 2 * Space.sm
                                        height: implicitHeight
                                        radius: 10
                                        color: colBox.modelData.focused ? root.accentAlpha(0.18)
                                                                        : Qt.lighter(Colors.background, 1.32)
                                        border {
                                            width: colBox.modelData.focused ? 1 : 0
                                            color: Colors.color4
                                        }
                                        Column {
                                            id: colStack
                                            anchors { top: parent.top; left: parent.left; right: parent.right
                                                      margins: Space.sm }
                                            spacing: Space.xs
                                            Repeater {
                                                model: colBox.modelData.windows || []
                                                delegate: WinChip {
                                                    required property var modelData
                                                    width: colStack.width
                                                    win: modelData
                                                    accent: colBox.modelData.focused
                                                    onActivated: root.activateWindow(modelData, wsCard.modelData)
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // a layout that reports no columns (or windows that
                            // all float): the flat window list
                            Column {
                                id: flatList
                                visible: wsCard.cols.length === 0 && wsCard.wins.length > 0
                                width: body.width
                                spacing: Space.xs
                                Repeater {
                                    model: wsCard.wins
                                    delegate: WinChip {
                                        required property var modelData
                                        width: flatList.width
                                        win: modelData
                                        accent: false
                                        onActivated: root.activateWindow(modelData, wsCard.modelData)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        Text {
            anchors.centerIn: flick
            visible: root.workspaces.length === 0
            text: "no workspaces reported by " + WmState.backend
            font { family: Type.face; pixelSize: Type.lg }
            color: Colors.muted
        }

        // ---- footer -------------------------------------------------------------
        Text {
            id: footer
            anchors { left: parent.left; bottom: parent.bottom; leftMargin: Space.xl; bottomMargin: Space.md }
            text: "click a window to focus it  ·  click a workspace to show it  ·  Esc closes"
            font { family: Type.face; pixelSize: Type.xs }
            color: Colors.muted
        }
    }
}
