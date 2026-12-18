import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../Theme"
import "keybinds.js" as KB

// Key overview: MOD+S (`echo x > $XDG_RUNTIME_DIR/qs-help`, like the
// launcher's FIFO). Nothing is listed by hand: the binds are read from niri's
// config.kdl (sections = the "// ── Name ──" comments, descriptions =
// hotkey-overlay-title, see keybinds.js) and re-read whenever the file
// changes or the overview opens, so a new or changed bind shows up at once.
// Colours follow the wallust palette (Colors), crossfading on a wallpaper
// switch like the rest of the shell. Type to filter; Esc / MOD+S / click
// outside closes.
PanelWindow {
    id: root
    visible: false
    color: "transparent"

    anchors { left: true; right: true; top: true; bottom: true }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    WlrLayershell.exclusiveZone: -1
    WlrLayershell.namespace: "qs-help"

    readonly property string configPath: Quickshell.env("HOME") + "/.config/niri/config.kdl"
    // WezTerm's own keys (panes etc.): the "-- help:" comments in wezterm.lua
    readonly property string weztermPath: Quickshell.env("HOME") + "/.config/wezterm/wezterm.lua"
    property var niriSections: []
    property var weztermSections: []
    readonly property var sections: root.niriSections.concat(root.weztermSections)
    property string query: ""
    property date loadedAt: new Date()
    property string _lastText: ""
    property string _lastWezterm: ""

    function load(text) {
        if (!text || text === root._lastText) return
        root._lastText = text
        root.niriSections = KB.parse(text)
        root.loadedAt = new Date()
    }
    function loadWezterm(text) {
        if (!text || text === root._lastWezterm) return
        root._lastWezterm = text
        root.weztermSections = KB.parseHelpComments(text, "WezTerm")
        root.loadedAt = new Date()
    }
    function matches(e) {
        const q = root.query.trim().toLowerCase()
        if (q === "") return true
        return e.title.toLowerCase().includes(q)
            || e.keys.join(" ").toLowerCase().includes(q)
            || e.keys.some(k => KB.chips(k).join(" ").toLowerCase().includes(q))
    }
    function accentAlpha(a) { return Qt.rgba(Colors.color4.r, Colors.color4.g, Colors.color4.b, a) }

    // config.kdl is a home-manager symlink into the store: a rebuild swaps the
    // target, which inotify on the old file can miss, hence also the re-read
    // on open
    FileView {
        id: config
        path: root.configPath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.load(text())
    }
    FileView {
        id: weztermConfig
        path: root.weztermPath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.loadWezterm(text())
    }

    // ---- trigger (same FIFO scheme as the launcher) ---------------------------
    readonly property string _fifoPath: Quickshell.env("XDG_RUNTIME_DIR") + "/qs-help"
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
            config.reload()
            weztermConfig.reload()
            search.text = ""
            flick.contentY = 0
            search.forceActiveFocus()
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

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(parent.width - 80, 1320)
        height: Math.min(parent.height - 80, header.height + flow.implicitHeight + 90)
        radius: 18
        color: Colors.background
        border { width: 1; color: root.accentAlpha(0.45) }
        MouseArea { anchors.fill: parent }   // clicks inside do not close

        // ---- header: title + search ---------------------------------------------
        Item {
            id: header
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: Space.xl }
            height: 44
            Row {
                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                spacing: Space.md
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: ""
                    font { family: Type.face; pixelSize: Type.xxl }
                    color: Colors.color4
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Shortcuts"
                    font { family: Type.face; pixelSize: Type.xl + 4; bold: true }
                    color: Colors.foreground
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "niri"
                    font { family: Type.face; pixelSize: Type.sm }
                    color: Colors.muted
                }
            }
            Rectangle {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                width: Math.min(360, parent.width * 0.4); height: 40
                radius: 10
                color: Qt.lighter(Colors.background, 1.3)
                border { width: 2; color: search.activeFocus ? Colors.color4 : "transparent" }
                Behavior on border.color { ColorAnimation { duration: Space.fast } }
                Row {
                    anchors { fill: parent; leftMargin: Space.md; rightMargin: Space.md }
                    spacing: Space.sm + 2
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: ""
                        font { family: Type.face; pixelSize: Type.lg }
                        color: Colors.muted
                    }
                    TextInput {
                        id: search
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 30
                        font { family: Type.face; pixelSize: Type.lg }
                        color: Colors.foreground
                        selectionColor: Colors.color4
                        clip: true
                        onTextChanged: root.query = text
                        Keys.onEscapePressed: e => { root.visible = false; e.accepted = true }
                        Keys.onUpPressed: e => { flick.contentY = Math.max(0, flick.contentY - 60); e.accepted = true }
                        Keys.onDownPressed: e => {
                            flick.contentY = Math.min(Math.max(0, flick.contentHeight - flick.height), flick.contentY + 60)
                            e.accepted = true
                        }
                        Text {
                            visible: search.text === ""
                            text: "search: screenshot, monitor, workspace…"
                            font: search.font
                            color: Colors.muted
                        }
                    }
                }
            }
        }

        // ---- sections -------------------------------------------------------------
        Flickable {
            id: flick
            anchors { top: header.bottom; left: parent.left; right: parent.right; bottom: footer.top
                      topMargin: Space.lg; leftMargin: Space.xl; rightMargin: Space.xl; bottomMargin: Space.sm }
            contentHeight: flow.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            // masonry: sections go, in config order, to the currently shortest
            // column (estimated from their entry count), so short sections do
            // not leave holes the way a wrapping grid does
            Row {
                id: flow
                width: flick.width
                spacing: Space.md + 2
                readonly property int columns: width > 1100 ? 3 : width > 700 ? 2 : 1
                readonly property real colWidth: (width - spacing * (columns - 1)) / columns
                readonly property var buckets: {
                    const cols = [], load = []
                    for (let c = 0; c < flow.columns; c++) { cols.push([]); load.push(0) }
                    root.sections.forEach((sec, i) => {
                        const n = sec.entries.filter(e => root.matches(e)).length
                        if (n === 0) return
                        const weight = 2 + sec.entries.filter(e => root.matches(e))
                                               .reduce((a, e) => a + (e.keys.length > 1 ? 1.6 : 1), 0)
                        let best = 0
                        for (let c = 1; c < load.length; c++) if (load[c] < load[best]) best = c
                        cols[best].push({ section: sec, index: i })
                        load[best] += weight
                    })
                    return cols
                }

                Repeater {
                    model: flow.buckets
                    delegate: Column {
                        id: column
                        required property var modelData
                        width: flow.colWidth
                        spacing: Space.md + 2
                        Repeater {
                            model: column.modelData
                            delegate: Rectangle {
                        id: section
                        required property var modelData
                        readonly property var sec: modelData.section
                        readonly property int index: modelData.index
                        readonly property var shown: sec.entries.filter(e => root.matches(e))
                        // each section gets its own palette colour for its header
                        readonly property color tint: [Colors.color4, Colors.color5, Colors.color6, Colors.color2,
                                                       Colors.color3, Colors.color1][index % 6]
                        visible: shown.length > 0
                        width: column.width
                        height: sectionCol.implicitHeight + 28
                        radius: 14
                        color: Qt.lighter(Colors.background, 1.18)

                        Column {
                            id: sectionCol
                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
                            spacing: Space.sm
                            Row {
                                spacing: Space.sm
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 4; height: 16; radius: 2
                                    color: section.tint
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: section.sec.name
                                    font { family: Type.face; pixelSize: Type.lg + 1; bold: true }
                                    color: section.tint
                                }
                            }
                            Repeater {
                                model: section.shown
                                delegate: Item {
                                    id: entry
                                    required property var modelData
                                    width: sectionCol.width
                                    height: Math.max(keyFlow.implicitHeight, descText.implicitHeight) + 4
                                    Flow {
                                        id: keyFlow
                                        width: entry.width * 0.5
                                        spacing: 4
                                        Repeater {
                                            model: entry.modelData.keys
                                            delegate: Row {
                                                id: combo
                                                required property string modelData
                                                required property int index
                                                spacing: 3
                                                Text {
                                                    visible: combo.index > 0
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: "/"
                                                    font { family: Type.face; pixelSize: Type.sm }
                                                    color: Colors.muted
                                                }
                                                Repeater {
                                                    model: KB.chips(combo.modelData)
                                                    delegate: Rectangle {
                                                        required property string modelData
                                                        readonly property bool isMod: modelData === "super"
                                                        height: 22; radius: 6
                                                        width: chip.implicitWidth + 12
                                                        color: isMod ? root.accentAlpha(0.22) : Qt.lighter(Colors.background, 1.6)
                                                        Text {
                                                            id: chip
                                                            anchors.centerIn: parent
                                                            text: parent.modelData
                                                            font { family: Type.face; pixelSize: Type.sm }
                                                            color: parent.isMod ? Colors.color4 : Colors.foreground
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                    Text {
                                        id: descText
                                        anchors { left: keyFlow.right; leftMargin: 10; right: parent.right; top: parent.top; topMargin: 2 }
                                        text: entry.modelData.title
                                        wrapMode: Text.WordWrap
                                        font { family: Type.face; pixelSize: Type.md + 1 }
                                        color: Colors.muted
                                    }
                                }
                            }
                        }
                    }

                        }
                    }
                }
            }
        }

        // nothing matches / nothing parsed
        Text {
            anchors.centerIn: flick
            visible: root.sections.every(s => !s.entries.some(e => root.matches(e)))
            text: root.sections.length === 0 ? "no binds found in " + root.configPath
                                             : "nothing matches “" + root.query + "”"
            font { family: Type.face; pixelSize: Type.lg }
            color: Colors.muted
        }

        // ---- footer: where it comes from, when it was read --------------------------
        Text {
            id: footer
            anchors { left: parent.left; bottom: parent.bottom; leftMargin: Space.xl; bottomMargin: Space.md }
            text: "read live from ~/.config/niri/config.kdl and ~/.config/wezterm/wezterm.lua  ·  updated " + Qt.formatTime(root.loadedAt, "hh:mm:ss")
                  + "  ·  Esc closes"
            font { family: Type.face; pixelSize: Type.xs }
            color: Colors.muted
        }
    }
}
