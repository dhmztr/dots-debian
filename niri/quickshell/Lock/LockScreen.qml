import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import "../Theme"
import "../Bar/Dashboard"

// Lock screen with the skullsaver animation as its backdrop.
//
// Locking uses ext-session-lock (WlSessionLock): the session is locked the moment
// it starts, and stays locked even if this shell crashes (niri keeps the lock;
// recover by running `gtklock` from a TTY with WAYLAND_DISPLAY set).
//
// Timeline after locking: the skull animates for `skullMinutes`, then the screen
// goes black and the monitors power off. Any key or mouse movement brings the
// skull back (and restarts the timer); typing shows the password field.
//
// Triggered over IPC: `quickshell ipc call lock lock` (wrapped by `qs-lock`,
// which swayidle / loginctl lock-session / the power menu use).
Scope {
    id: root

    readonly property int skullMinutes: 15
    readonly property int skullFps: 20

    property bool locked: false
    property bool blanked: false      // skull time is over: black, monitors off
    property bool uiShown: false      // password UI visible (recent activity)
    property bool busy: false         // PAM conversation running
    property string status: ""
    property string frame: ""         // current skull frame (Qt StyledText)
    property string _pw: ""
    // no skull frames (binary missing / crashed / not started yet): never leave
    // a bare black lock screen - show the clock and password field instead
    readonly property bool _showUi: !root.blanked && (root.uiShown || root.frame === "")

    function lock() {
        if (root.locked) return
        root.status = ""
        root.blanked = false
        root.uiShown = false
        root.locked = true
        console.info("LockScreen: locked")
        _skullTimer.restart()
    }
    // stop every lock-only timer: the 15-min blank timer used to keep running
    // after unlocking and powered the monitors off on the unlocked desktop
    function unlock() {
        _skullTimer.stop()
        _uiTimer.stop()
        root.blanked = false
        root.uiShown = false
        root.status = ""
        root.frame = ""
        root.locked = false
        console.info("LockScreen: unlocked")
    }
    // key press / mouse movement on a lock surface
    function activity() {
        if (!root.locked) return
        root.blanked = false
        root.uiShown = true
        _uiTimer.restart()
        _skullTimer.restart()
    }
    function submit(pw) {
        if (root.busy || pw === "") return
        root._pw = pw
        root.busy = true
        root.status = ""
        pam.start()
    }

    IpcHandler {
        target: "lock"
        function lock(): void { root.lock() }
    }

    // one surface per screen (the surface is the lock's delegate component)
    WlSessionLock {
        locked: root.locked
        WlSessionLockSurface {
            id: surf
            color: "black"

            Item {
                id: content
                anchors.fill: parent
                focus: true
                Keys.onPressed: ev => {
                    root.activity()
                    // first key goes straight into the field
                    if (!pw.activeFocus) {
                        pw.forceActiveFocus()
                        if (ev.text && ev.text.length === 1 && ev.key !== Qt.Key_Escape
                            && ev.key !== Qt.Key_Return && ev.key !== Qt.Key_Enter) {
                            pw.text += ev.text
                            ev.accepted = true
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onPositionChanged: root.activity()
                    onClicked: { root.activity(); pw.forceActiveFocus() }
                }

                // skull backdrop
                Text {
                    id: skullText
                    anchors.centerIn: parent
                    visible: !root.blanked && root.frame !== ""
                    text: root.frame
                    textFormat: Text.StyledText
                    font: fm.font
                    color: "#888888"
                    lineHeightMode: Text.FixedHeight
                    lineHeight: fm.lineSpacing
                    renderType: Text.QtRendering
                    scale: implicitWidth > 0 && implicitHeight > 0
                        ? Math.min(surf.width / implicitWidth, surf.height / implicitHeight) : 1
                    opacity: root.uiShown ? 0.35 : 1.0
                    Behavior on opacity { NumberAnimation { duration: 250 } }
                }

                // password UI
                Column {
                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: parent.height * 0.12 }
                    spacing: 14
                    opacity: root._showUi ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: 200 } }

                    Text {
                        id: clock
                        anchors.horizontalCenter: parent.horizontalCenter
                        property var now: new Date()
                        text: Qt.formatDateTime(now, "HH:mm")
                        font.family: "Iosevka Nerd Font"; font.pixelSize: 64; font.weight: Font.Light
                        color: Colors.foreground
                        Timer { interval: 5000; running: root._showUi; repeat: true; triggeredOnStart: true
                                onTriggered: clock.now = new Date() }
                    }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 320; height: 46; radius: 12
                        color: Qt.rgba(0, 0, 0, 0.6)
                        border.width: 2
                        border.color: root.status !== "" ? Colors.color1
                                    : pw.activeFocus ? Colors.color4
                                    : Qt.rgba(Colors.color4.r, Colors.color4.g, Colors.color4.b, 0.4)
                        TextInput {
                            id: pw
                            anchors { fill: parent; leftMargin: 18; rightMargin: 18 }
                            verticalAlignment: TextInput.AlignVCenter
                            clip: true
                            echoMode: TextInput.Password
                            passwordCharacter: "●"
                            passwordMaskDelay: 0
                            maximumLength: 256
                            font.family: "Iosevka Nerd Font"; font.pixelSize: 16
                            color: Colors.foreground
                            enabled: !root.busy
                            onTextChanged: root.activity()
                            onAccepted: { root.submit(pw.text); pw.text = "" }
                            Keys.onEscapePressed: pw.text = ""
                        }
                        Text {
                            anchors { left: parent.left; leftMargin: 18; verticalCenter: parent.verticalCenter }
                            visible: pw.text === ""
                            text: root.busy ? "Checking…" : "Password"
                            font.family: "Iosevka Nerd Font"; font.pixelSize: 15
                            color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.4)
                        }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 320
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        visible: root.status !== ""
                        text: root.status
                        font.family: "Iosevka Nerd Font"; font.pixelSize: 12
                        color: Colors.color1
                    }
                }
            }
        }
    }

    // ---- authentication --------------------------------------------------
    PamContext {
        id: pam
        config: "qs-lock"     // /etc/pam.d/qs-lock (niri/pam.d/qs-lock); without it PAM uses "other"
        onPamMessage: {
            if (pam.responseRequired) pam.respond(root._pw)
        }
        onCompleted: result => {
            root.busy = false
            root._pw = ""
            if (result === PamResult.Success) {
                root.unlock()
            } else {
                root.status = "Wrong password"
            }
        }
        onError: err => {
            root.busy = false
            root._pw = ""
            root.status = "Authentication error"
        }
    }

    // ---- timeline --------------------------------------------------------
    Timer {
        id: _skullTimer
        interval: root.skullMinutes * 60000
        onTriggered: {
            if (!root.locked) return   // never blank an unlocked desktop
            root.blanked = true
            root.uiShown = false
            _dpms.running = false; _dpms.running = true
        }
    }
    Timer {
        id: _uiTimer
        interval: 12000
        onTriggered: if (!root.busy) root.uiShown = false
    }
    Process { id: _dpms; command: ["niri", "msg", "action", "power-off-monitors"] }

    // ---- skull animation -------------------------------------------------
    // Fixed grid (~150 columns, rows from the primary screen's aspect and the
    // font's cell ratio); every surface scales the text to fit its screen, so
    // one process feeds all monitors and the per-frame cost stays bounded.
    FontMetrics { id: fm; font.family: "Iosevka Nerd Font"; font.pixelSize: 14 }
    readonly property var _primary: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    readonly property int cols: 150
    readonly property int rows: {
        if (!_primary || _primary.width <= 0 || fm.lineSpacing <= 0) return 46
        // advance of a glyph, not averageCharacterWidth (the Nerd Font's average
        // includes wide icons and overstates the cell width)
        const r = Math.round(cols * (_primary.height / _primary.width)
                             * (fm.advanceWidth("M") / fm.lineSpacing))
        return Math.max(20, Math.min(120, r))
    }

    Process {
        id: _skull
        running: root.locked && !root.blanked
        // Settings > MISC "no scream": idle animation only (--calm)
        command: ["skullsaver", "--stream", root.cols + "x" + root.rows, "--fps", String(root.skullFps)]
                 .concat(SettingsState.skullCalm ? ["--calm"] : [])
        stdout: SplitParser { onRead: data => root.frame = data }
        // missing binary / crash: keep the plain lock screen, just no skull
        onExited: (code, status) => {
            if (root.locked && !root.blanked)
                console.warn("LockScreen: skullsaver exited (code " + code + "), showing plain lock screen")
            root.frame = ""
        }
    }
    onRowsChanged: if (_skull.running) { _skull.running = false; _skull.running = true }
}
