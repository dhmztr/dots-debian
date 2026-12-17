import QtQuick
import Quickshell
import Quickshell.Io

// dmenu-compatible picker for scripts (bin/qs-dmenu): a filterable list, or
// a hidden password field. qs-dmenu stores the lines in a file and calls
// `quickshell ipc call dmenu open <items> <fifo> <prompt> <password>`; the
// answer goes back through the fifo ("ok" + the line, or "cancel").
// Used by qutebrowser's Bitwarden script (,b) instead of rofi.
//   type to filter, ↑/↓ pick, Enter choose (no match: the typed text),
//   Esc / click outside cancels.
// A managed window so it gets keyboard focus; xmonad.hs makes it
// fullscreen (title "qs-dmenu").
FloatingWindow {
    id: root
    visible: false
    title: "qs-dmenu"
    color: Qt.rgba(0.04, 0.035, 0.07, 0.82)

    property string prompt: ""
    property bool password: false
    property var all: []
    property var shown: []
    property string _out: ""
    property bool _answered: true

    function filter() {
        const q = input.text.trim().toLowerCase()
        root.shown = q === "" ? root.all : root.all.filter(l => l.toLowerCase().includes(q))
        list.currentIndex = 0
    }

    // reply once, then hide; the fifo reader (qs-dmenu) is waiting for it
    function answer(ok, text) {
        if (root._answered) return
        root._answered = true
        replier.payload = ok ? "ok\n" + text + "\n" : "cancel\n"
        replier.command = ["sh", "-c", "cat > \"$1\"", "_", root._out]
        replier.running = true
        input.text = ""          // do not keep a password around
        root.visible = false
    }
    function accept() {
        if (root.password) { root.answer(true, input.text); return }
        const i = list.currentIndex
        root.answer(true, i >= 0 && i < root.shown.length ? root.shown[i] : input.text)
    }

    Process {
        id: replier
        property string payload: ""
        stdinEnabled: true
        onStarted: { write(payload); stdinEnabled = false; payload = "" }
        onExited: stdinEnabled = true
    }
    Process {
        id: loader
        stdout: StdioCollector {
            onStreamFinished: {
                root.all = this.text.split("\n").filter(l => l !== "")
                root.filter()
            }
        }
    }

    IpcHandler {
        target: "dmenu"
        function open(items: string, out: string, prompt: string, password: bool): void {
            if (!root._answered) root.answer(false, "")   // an older request: cancel it
            root._out = out
            root._answered = false
            root.prompt = prompt
            root.password = password
            root.all = []; root.shown = []
            input.text = ""
            if (!password) {
                loader.command = ["cat", items]
                loader.running = false; loader.running = true
            }
            root.visible = true
            input.forceActiveFocus()
        }
    }

    // closed any other way (focus lost, xmonad close): that is a cancel
    onVisibleChanged: if (!visible) root.answer(false, "")

    MouseArea { anchors.fill: parent; onClicked: root.answer(false, "") }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(parent.width - 80, 620)
        height: root.password ? 44 + 40 : Math.min(parent.height - 160, 44 + 40 + 14 + Math.max(1, root.shown.length) * 44)
        radius: 16
        color: Colors.background
        border { width: 1; color: Qt.rgba(Colors.purple.r, Colors.purple.g, Colors.purple.b, 0.45) }
        MouseArea { anchors.fill: parent }

        Column {
            anchors { fill: parent; margins: 20 }
            spacing: 14

            Rectangle {
                width: parent.width; height: 44
                radius: 10
                color: Colors.surface
                border { width: 2; color: input.activeFocus ? Colors.purple : "transparent" }
                Row {
                    anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                    spacing: 10
                    Text {
                        id: promptText
                        anchors.verticalCenter: parent.verticalCenter
                        text: (root.password ? "\uf023  " : "") + root.prompt
                        visible: text !== ""
                        font { family: Colors.font; pixelSize: 14; bold: true }
                        color: Colors.purple
                    }
                    TextInput {
                        id: input
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - (promptText.visible ? promptText.implicitWidth + 10 : 0)
                        font { family: Colors.font; pixelSize: 14 }
                        color: Colors.foreground
                        selectionColor: Colors.purple
                        echoMode: root.password ? TextInput.Password : TextInput.Normal
                        passwordCharacter: "•"
                        clip: true
                        onTextChanged: if (!root.password) root.filter()
                        Keys.onEscapePressed: e => { root.answer(false, ""); e.accepted = true }
                        Keys.onReturnPressed: e => { root.accept(); e.accepted = true }
                        Keys.onEnterPressed: e => { root.accept(); e.accepted = true }
                        Keys.onUpPressed: e => { list.decrementCurrentIndex(); e.accepted = true }
                        Keys.onDownPressed: e => { list.incrementCurrentIndex(); e.accepted = true }
                        Keys.onTabPressed: e => { list.incrementCurrentIndex(); e.accepted = true }
                        Text {
                            visible: input.text === ""
                            text: root.password ? "password" : "search"
                            font: input.font
                            color: Colors.muted
                        }
                    }
                }
            }

            ListView {
                id: list
                visible: !root.password
                width: parent.width
                height: parent.height - 44 - 14
                clip: true
                spacing: 4
                model: root.shown
                highlightMoveDuration: 80
                boundsBehavior: Flickable.StopAtBounds
                delegate: Rectangle {
                    id: row
                    required property string modelData
                    required property int index
                    readonly property bool current: ListView.isCurrentItem
                    width: list.width
                    height: 40
                    radius: 10
                    color: current ? Colors.purple : rowMouse.containsMouse ? Colors.surface : "transparent"
                    Behavior on color { ColorAnimation { duration: 100 } }
                    Text {
                        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter
                                  leftMargin: 14; rightMargin: 14 }
                        text: row.modelData
                        elide: Text.ElideRight
                        font { family: Colors.font; pixelSize: 13 }
                        color: row.current ? Colors.background : Colors.foreground
                    }
                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: { list.currentIndex = row.index; root.accept() }
                    }
                }
                Text {
                    anchors.centerIn: parent
                    visible: root.shown.length === 0
                    text: root.all.length === 0 ? "…" : "no match: Enter uses the typed text"
                    font { family: Colors.font; pixelSize: 13 }
                    color: Colors.muted
                }
            }
        }
    }
}
