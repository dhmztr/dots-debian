pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../Theme"

// Slack on the bar, independent of its tray icon:
//   installed / running  `command -v slack` / `pgrep -x slack`
//   unread               Slack notifications that reached this shell's
//                        notification server (NotifState) since Slack last
//                        had focus; reset when a Slack window gets focus or
//                        on click
QtObject {
    id: root

    property bool installed: false
    property bool running: false
    property int unread: 0
    property string lastFrom: ""

    readonly property bool focused: {
        const w = WmState.focusedWindow
        return !!w && /slack/i.test(w.app_id || "")
    }
    onFocusedChanged: if (focused) root.unread = 0

    function open() {
        root.unread = 0
        // running `slack` again brings up the open instance
        Quickshell.execDetached(["slack"])
    }

    property var _seen: ({})
    readonly property Connections _notifs: Connections {
        target: NotifState
        function onChanged() {
            const n = NotifState.history[0]
            if (!n || root._seen[n.id]) return
            root._seen[n.id] = true
            if (!/slack/i.test(n.appName || "")) return
            if (root.focused) return
            root.unread += 1
            root.lastFrom = n.summary || ""
        }
    }

    readonly property Process _poll: Process {
        command: ["sh", "-c", "command -v slack >/dev/null && echo 1 || echo 0; pgrep -x slack >/dev/null && echo 1 || echo 0"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const l = this.text.split("\n")
                root.installed = l[0] === "1"
                root.running = l[1] === "1"
            }
        }
    }
    readonly property Timer _tick: Timer {
        interval: 3000; running: true; repeat: true
        onTriggered: { root._poll.running = false; root._poll.running = true }
    }
}
