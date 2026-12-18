import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../Theme"

// Type a shell command, watch it run, popup closes itself once it exits.
// Toggled the same way as Launcher: the compositor's own keybind config
// writes to a FIFO, a long-lived reader process here picks it up
// (MOD+SHIFT+RETURN in niri).
PanelWindow {
    id: root
    visible: false
    color: "transparent"

    anchors { left: true; right: true; top: true; bottom: true }
    WlrLayershell.layer: WlrLayer.Overlay
    // See Launcher.qml: exclusive-while-visible avoids racing other quickshell
    // overlay surfaces for text-input-v3 focus under OnDemand.
    WlrLayershell.keyboardFocus: root.visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusiveZone: -1

    property bool running: false
    property int exitCode: -1
    property var outputLines: []

    readonly property string _fifoPath: Quickshell.env("XDG_RUNTIME_DIR") + "/qs-quickrun"
    readonly property Process _setup: Process {
        command: ["sh", "-c", "rm -f \"$1\"; mkfifo \"$1\"", "_", root._fifoPath]
        running: true
        stdout: StdioCollector { onStreamFinished: root._reader.running = true }
    }
    readonly property Process _reader: Process {
        running: false
        command: ["sh", "-c", "read -r line < \"$1\"; printf '%s' \"$line\"", "_", root._fifoPath]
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
            cmdInput.text = ""
            root.outputLines = []
            root.exitCode = -1
            root.running = false
            cmdInput.forceActiveFocus()
        } else {
            if (root.running) runProc.running = false
        }
    }

    function appendLine(line) {
        root.outputLines = root.outputLines.concat([line])
    }

    // Fat-finger guard, not a sandbox: the command still runs as you, as
    // anything you type. This only catches the classic "oh no" one-liners
    // typed too fast in a popup that's trying to close itself - it is not
    // and cannot be a security boundary against someone who means it.
    readonly property var _dangerPatterns: [
        /\brm\s+(-[a-z]*r[a-z]*f[a-z]*|-[a-z]*f[a-z]*r[a-z]*)\s+(\/\*?($|\s)|~($|\s|\/)|\*($|\s)|\.\s*$|\$HOME\b)/i,
        /\bmkfs(\.\w+)?\b/i,
        /\bdd\b.*\bof=\/dev\/(sd|nvme|vd|hd)/i,
        />\s*\/dev\/(sd|nvme|vd|hd)/i,
        /:\(\)\s*\{\s*:\s*\|\s*:\s*&\s*\}\s*;\s*:/,  // fork bomb
        /\bchmod\s+(-[a-z]*r[a-z]*|--recursive)\S*\s+[0-7]{3,4}\s+\/($|\s)/i,
        /\bshred\b.*\/dev\//i,
    ]
    function isDangerous(cmd) {
        return root._dangerPatterns.some(p => p.test(cmd))
    }

    function runCommand(cmd) {
        if (cmd.trim() === "") return
        root.outputLines = []
        root.exitCode = -1
        if (root.isDangerous(cmd)) {
            root.outputLines = ["blocked - looks like " + cmd.trim() + " would wreck something.",
                                 "run it in a real terminal if you actually mean it."]
            root.exitCode = -2
            closeTimer.interval = 2500
            closeTimer.restart()
            return
        }
        root.running = true
        runProc.command = ["sh", "-c", cmd]
        runProc.running = false
        runProc.running = true
    }

    function _copyOutput() {
        if (root.outputLines.length === 0) return
        // detached (setsid -f): wl-copy forks and holds the clipboard itself,
        // it must outlive this Process object once the popup closes
        copyProc.command = ["setsid", "-f", "sh", "-c", "printf '%s' \"$1\" | wl-copy",
                             "_", root.outputLines.join("\n")]
        copyProc.running = false
        copyProc.running = true
    }
    readonly property Process copyProc: Process { id: copyProc; running: false }

    readonly property Process runProc: Process {
        id: runProc
        stdout: SplitParser { splitMarker: "\n"; onRead: line => root.appendLine(line) }
        stderr: SplitParser { splitMarker: "\n"; onRead: line => root.appendLine(line) }
        onExited: (code, status) => {
            root.running = false
            root.exitCode = code
            root._copyOutput()
            closeTimer.interval = 1100
            closeTimer.restart()
        }
    }

    // glance at the result, then gone - the point is "run it and get out of the way"
    readonly property Timer closeTimer: Timer { interval: 1100; onTriggered: root.visible = false }

    MouseArea { anchors.fill: parent; onClicked: root.visible = false }

    Rectangle {
        anchors.centerIn: parent
        width: 620; height: 360
        color: Colors.background
        radius: 12
        border.color: Qt.rgba(Colors.color4.r, Colors.color4.g, Colors.color4.b, 0.35)
        border.width: 1
        MouseArea { anchors.fill: parent }

        Column {
            anchors { fill: parent; margins: 14 }
            spacing: 8

            Rectangle {
                width: parent.width; height: 40; radius: 8
                color: Qt.lighter(Colors.background, 1.3)
                border.color: cmdInput.activeFocus ? Colors.color4 : "transparent"
                border.width: 2
                Row {
                    anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                    spacing: 8
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: ""
                        font.family: "Iosevka Nerd Font"; font.pixelSize: 14
                        color: root.running ? Colors.color3 : Colors.muted
                    }
                    TextInput {
                        id: cmdInput
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 30
                        font.pixelSize: 13; font.family: "Iosevka Nerd Font"
                        color: Colors.foreground
                        selectionColor: Colors.color4
                        enabled: !root.running
                        Keys.onReturnPressed: root.runCommand(text)
                        Keys.onEnterPressed: root.runCommand(text)
                        Keys.onEscapePressed: root.visible = false
                    }
                }
            }

            Flickable {
                id: outFlick
                width: parent.width; height: parent.height - 40 - 8
                contentHeight: outCol.implicitHeight; clip: true
                boundsBehavior: Flickable.StopAtBounds
                onContentHeightChanged: contentY = Math.max(0, contentHeight - height)

                Column {
                    id: outCol
                    width: parent.width
                    Repeater {
                        model: root.outputLines
                        delegate: Text {
                            required property string modelData
                            width: outFlick.width
                            text: modelData
                            wrapMode: Text.Wrap
                            font.family: "Iosevka Nerd Font"; font.pixelSize: 11
                            color: Colors.muted
                        }
                    }
                    Text {
                        visible: !root.running && root.exitCode >= 0
                        width: outFlick.width
                        text: "[exit " + root.exitCode + "]" + (root.outputLines.length > 0 ? "  (output copied)" : "")
                        font.family: "Iosevka Nerd Font"; font.pixelSize: 11
                        color: root.exitCode === 0 ? Colors.color2 : Colors.color1
                    }
                    Text {
                        visible: root.exitCode === -2
                        width: outFlick.width
                        text: "[blocked]"
                        font.family: "Iosevka Nerd Font"; font.pixelSize: 11
                        color: Colors.color1
                    }
                }
            }
        }
    }
}
