import QtQuick
import Quickshell.Io
import "../../Theme"
import "../../Notifications"

Item {
    id: root
    height: col.implicitHeight

    // a dashboard toggle tile, same look as the network / bluetooth / night
    // light / DND cards above
    component ToggleCard: Rectangle {
        id: card
        property bool on: false
        property color accent: Colors.color4
        property string icon: ""
        property string label: ""
        signal clicked()
        width: (parent.width - 8) / 2; height: 68; radius: 10
        color: on ? Qt.rgba(accent.r, accent.g, accent.b, 0.13) : Qt.lighter(Colors.background, 1.25)
        Behavior on color { ColorAnimation { duration: 150 } }
        border.color: on ? Qt.rgba(accent.r, accent.g, accent.b, 0.4) : "transparent"
        border.width: 1
        Rectangle {
            anchors { fill: parent; margins: -3 }
            radius: parent.radius + 3; z: -1; color: "transparent"
            border.width: 3
            border.color: Qt.rgba(card.accent.r, card.accent.g, card.accent.b, card.on ? 0.18 : 0)
            Behavior on border.color { ColorAnimation { duration: 200 } }
        }
        Column {
            anchors { left: parent.left; top: parent.top; margins: 10 }
            spacing: 3
            Text {
                text: card.icon
                font.family: "Iosevka Nerd Font"; font.pixelSize: 18
                color: card.on ? card.accent : Colors.color8
                Behavior on color { ColorAnimation { duration: 150 } }
            }
            Text {
                text: card.label
                font.family: "Iosevka Nerd Font"; font.pixelSize: 11
                color: Colors.color6; elide: Text.ElideRight; width: card.width - 20
            }
        }
        Rectangle {
            anchors { right: parent.right; top: parent.top; margins: 8 }
            width: 7; height: 7; radius: 4
            color: card.on ? card.accent : Qt.lighter(Colors.background, 1.6)
            Behavior on color { ColorAnimation { duration: 200 } }
        }
        MouseArea { anchors.fill: parent; onClicked: card.clicked() }
    }

    // audio comes from PipeWire events (Theme/AudioState), no polling
    readonly property int  volume:   AudioState.volume
    readonly property bool muted:    AudioState.muted
    readonly property bool micMuted: AudioState.micMuted
    property int  brightness: 50
    // night light lives in the NightLight singleton (shared by all screens)
    readonly property bool eyeHealth: NightLight.active

    // which monitor this instance controls; eDP-2 is the laptop panel
    // (brightnessctl), everything else is the external MSI over DDC/CI (ddcutil)
    property string screenName: ""
    // laptop panel connector is eDP-* (here eDP-1); anything else is external
    readonly property bool _isInternal: screenName.indexOf("eDP") === 0
    onScreenNameChanged: {
        if (_isInternal) { _brightProc.running = false; _brightProc.running = true }
        else             { _ddcGet.running = false;     _ddcGet.running = true }
    }

    // expose weather data so the dashboard hero can reuse it
    property alias weatherIcon: wxData.wIcon
    property alias weatherTemp: wxData.temp
    property alias weatherDesc: wxData.desc

    readonly property bool _panelOpen: DashboardState.volPanelScreen === root.screenName

    readonly property Process _brightProc: Process {
        command: ["sh","-c","echo $(( $(brightnessctl get -d amdgpu_bl1) * 100 / $(brightnessctl max -d amdgpu_bl1) ))"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                const v = parseInt(this.text.trim())
                if (!isNaN(v)) root.brightness = v
            }
        }
    }
    // only the laptop panel polls brightnessctl, and only while the panel is open
    Timer { interval: 3000; running: root._isInternal && root._panelOpen; triggeredOnStart: true; repeat: true
            onTriggered: { root._brightProc.running=false; root._brightProc.running=true } }

    Process { id: _brightSet;  running: false }

    // external monitor (MSI MAG271R) brightness over DDC/CI - debounced because
    // ddcutil is slow (~200ms/call) and slider drags fire setBrightness rapidly
    property int _ddcPending: -1
    Process { id: _ddcSet; running: false }
    Timer {
        id: _ddcTimer; interval: 250
        onTriggered: {
            if (root._ddcPending < 0) return
            _ddcSet.command = ["ddcutil", "--model", "MSI MAG271R", "--noverify",
                               "setvcp", "10", String(root._ddcPending)]
            _ddcSet.running = false; _ddcSet.running = true
        }
    }
    // read the external monitor's current brightness (once, on this screen)
    Process {
        id: _ddcGet
        command: ["ddcutil", "--model", "MSI MAG271R", "--brief", "getvcp", "10"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                // brief format: "VCP 10 C <current> <max>"
                const p = this.text.trim().split(/\s+/)
                const cur = parseInt(p[3]); const max = parseInt(p[4])
                if (!isNaN(cur) && max > 0) root.brightness = Math.round(cur / max * 100)
            }
        }
    }

    function setVolume(v)   { AudioState.setVolume(v) }
    function toggleMute()    { AudioState.toggleMute() }
    function toggleMicMute() { AudioState.toggleMicMute() }
    function setBrightness(v) {
        root.brightness = v
        if (root._isInternal) {
            _brightSet.command = ["brightnessctl","set","-d","amdgpu_bl1",v+"%"]
            _brightSet.running = false; _brightSet.running = true
        } else {
            // external MSI monitor, throttled via _ddcTimer (ddcutil is slow)
            root._ddcPending = v
            _ddcTimer.restart()
        }
    }
    Row {
        id: col
        width: parent.width
        spacing: 12

        // ── Left column: toggles + calendar (always open) ───────────
        Column {
            width: Math.round((parent.width - 12) * 0.54)
            spacing: 10

        Grid {
            width: parent.width
            columns: 2
            columnSpacing: 8; rowSpacing: 8

            Rectangle {
                id: netCard
                readonly property bool _connected: NetworkState.connType !== ""
                readonly property bool _isEther:   NetworkState.connType === "ethernet"
                readonly property color _accent:   _isEther ? Colors.color5 : Colors.color4

                width: (parent.width - 8) / 2; height: 68; radius: 10
                color: _connected
                    ? Qt.rgba(_accent.r, _accent.g, _accent.b, 0.13)
                    : Qt.lighter(Colors.background, 1.25)
                Behavior on color { ColorAnimation { duration: 150 } }
                border.color: _connected
                    ? Qt.rgba(_accent.r, _accent.g, _accent.b, 0.4)
                    : "transparent"
                border.width: 1
                Rectangle {
                    anchors { fill: parent; margins: -3 }
                    radius: parent.radius + 3; z: -1; color: "transparent"
                    border.width: 3
                    border.color: Qt.rgba(netCard._accent.r, netCard._accent.g, netCard._accent.b, netCard._connected ? 0.18 : 0)
                    Behavior on border.color { ColorAnimation { duration: 200 } }
                }
                Column {
                    anchors { left: parent.left; top: parent.top; margins: 10 }
                    spacing: 3
                    Text {
                        text: netCard._isEther ? "\u{F0200}"
                            : NetworkState.wifiOn ? "\u{F0928}" : "\u{F092D}"
                        font.family: "Iosevka Nerd Font"; font.pixelSize: 18
                        color: netCard._connected ? netCard._accent : Colors.color8
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }
                    Text {
                        text: netCard._isEther ? "Ethernet"
                            : NetworkState.wifiName !== "" ? NetworkState.wifiName
                            : NetworkState.wifiOn ? "Wi-Fi on" : "Wi-Fi off"
                        font.family: "Iosevka Nerd Font"; font.pixelSize: 11
                        color: Colors.color6; elide: Text.ElideRight; width: 80
                    }
                }
                Rectangle {
                    anchors { right: parent.right; top: parent.top; margins: 8 }
                    width: 7; height: 7; radius: 4
                    color: netCard._connected ? Colors.color2 : Qt.lighter(Colors.background, 1.6)
                    Behavior on color { ColorAnimation { duration: 200 } }
                }
                // Ethernet cannot be toggled via nmcli radio wifi
                MouseArea {
                    anchors.fill: parent
                    enabled: !netCard._isEther
                    cursorShape: netCard._isEther ? Qt.ArrowCursor : Qt.PointingHandCursor
                    onClicked: NetworkState.toggleWifi()
                }
            }

            Rectangle {
                id: btCard
                width: (parent.width - 8) / 2; height: 68; radius: 10
                color: NetworkState.btOn
                    ? Qt.rgba(Colors.color5.r, Colors.color5.g, Colors.color5.b, 0.13)
                    : Qt.lighter(Colors.background, 1.25)
                Behavior on color { ColorAnimation { duration: 150 } }
                border.color: NetworkState.btOn
                    ? Qt.rgba(Colors.color5.r, Colors.color5.g, Colors.color5.b, 0.4)
                    : "transparent"
                border.width: 1
                Rectangle {
                    anchors { fill: parent; margins: -3 }
                    radius: parent.radius + 3; z: -1; color: "transparent"
                    border.width: 3
                    border.color: Qt.rgba(Colors.color5.r, Colors.color5.g, Colors.color5.b, NetworkState.btOn ? 0.18 : 0)
                    Behavior on border.color { ColorAnimation { duration: 200 } }
                }
                Column {
                    anchors { left: parent.left; top: parent.top; margins: 10 }
                    spacing: 3
                    Text {
                        text: NetworkState.btOn ? (NetworkState.btConn ? "\u{F00B1}" : "\u{F00AF}") : "\u{F00B2}"
                        font.family: "Iosevka Nerd Font"; font.pixelSize: 18
                        color: NetworkState.btOn ? Colors.color5 : Colors.color8
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }
                    Text {
                        text: NetworkState.btDevice !== "" ? NetworkState.btDevice : "Bluetooth"
                        font.family: "Iosevka Nerd Font"; font.pixelSize: 11
                        color: Colors.color6; elide: Text.ElideRight; width: 80
                    }
                }
                Rectangle {
                    anchors { right: parent.right; top: parent.top; margins: 8 }
                    width: 7; height: 7; radius: 4
                    color: NetworkState.btOn ? Colors.color2 : Qt.lighter(Colors.background, 1.6)
                    Behavior on color { ColorAnimation { duration: 200 } }
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: NetworkState.toggleBluetooth()
                }
            }

            Rectangle {
                id: eyeCard
                width: (parent.width - 8) / 2; height: 68; radius: 10
                color: root.eyeHealth
                    ? Qt.rgba(Colors.color3.r, Colors.color3.g, Colors.color3.b, 0.13)
                    : Qt.lighter(Colors.background, 1.25)
                Behavior on color { ColorAnimation { duration: 150 } }
                border.color: root.eyeHealth
                    ? Qt.rgba(Colors.color3.r, Colors.color3.g, Colors.color3.b, 0.4)
                    : "transparent"
                border.width: 1
                Rectangle {
                    anchors { fill: parent; margins: -3 }
                    radius: parent.radius + 3; z: -1; color: "transparent"
                    border.width: 3
                    border.color: Qt.rgba(Colors.color3.r, Colors.color3.g, Colors.color3.b, root.eyeHealth ? 0.18 : 0)
                    Behavior on border.color { ColorAnimation { duration: 200 } }
                }
                Column {
                    anchors { left: parent.left; top: parent.top; margins: 10 }
                    spacing: 3
                    Text {
                        text: "\u{F0290}"
                        font.family: "Iosevka Nerd Font"; font.pixelSize: 18
                        color: root.eyeHealth ? Colors.color3 : Colors.color8
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }
                    Text {
                        text: root.eyeHealth ? "Night light" : "Eye Health"
                        font.family: "Iosevka Nerd Font"; font.pixelSize: 11
                        color: Colors.color6
                    }
                }
                Rectangle {
                    anchors { right: parent.right; top: parent.top; margins: 8 }
                    width: 7; height: 7; radius: 4
                    color: root.eyeHealth ? Colors.color2 : Qt.lighter(Colors.background, 1.6)
                    Behavior on color { ColorAnimation { duration: 200 } }
                }
                MouseArea {
                    anchors.fill: parent
                    // manual choice holds until the schedule's next start/end hour
                    onClicked: NightLight.toggle()
                }
            }

            Rectangle {
                id: dndCard
                width: (parent.width - 8) / 2; height: 68; radius: 10
                color: NotifState.dnd
                    ? Qt.rgba(Colors.color1.r, Colors.color1.g, Colors.color1.b, 0.13)
                    : Qt.lighter(Colors.background, 1.25)
                Behavior on color { ColorAnimation { duration: 150 } }
                border.color: NotifState.dnd
                    ? Qt.rgba(Colors.color1.r, Colors.color1.g, Colors.color1.b, 0.4)
                    : "transparent"
                border.width: 1
                Rectangle {
                    anchors { fill: parent; margins: -3 }
                    radius: parent.radius + 3; z: -1; color: "transparent"
                    border.width: 3
                    border.color: Qt.rgba(Colors.color1.r, Colors.color1.g, Colors.color1.b, NotifState.dnd ? 0.18 : 0)
                    Behavior on border.color { ColorAnimation { duration: 200 } }
                }
                Column {
                    anchors { left: parent.left; top: parent.top; margins: 10 }
                    spacing: 3
                    Text {
                        text: "\u{F1F6}"
                        font.family: "Iosevka Nerd Font"; font.pixelSize: 18
                        color: NotifState.dnd ? Colors.color1 : Colors.color8
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }
                    Text {
                        text: "Do Not Disturb"
                        font.family: "Iosevka Nerd Font"; font.pixelSize: 11
                        color: Colors.color6
                    }
                }
                Rectangle {
                    anchors { right: parent.right; top: parent.top; margins: 8 }
                    width: 7; height: 7; radius: 4
                    color: NotifState.dnd ? Colors.color1 : Qt.lighter(Colors.background, 1.6)
                    Behavior on color { ColorAnimation { duration: 200 } }
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: NotifState.dnd = !NotifState.dnd
                }
            }

            // record the focused monitor; while recording: elapsed time, click stops
            ToggleCard {
                on: RecState.active
                accent: Colors.color1
                icon: "\u{F044A}"
                label: RecState.active ? "Rec " + RecState.clock : "Record screen"
                onClicked: RecState.active ? RecState.stop() : _recStart.running = true
            }
        }
        Process { id: _recStart; command: ["screenrec", "output"] }

            CalendarWidget {
                width: parent.width
            }
        }

        // ── Right column: weather, always expanded, compact ─────────
        Column {
            width: parent.width - Math.round((parent.width - 12) * 0.54) - 12
            spacing: 8

            // Hidden data driver
            WeatherWidget {
                id: wxData
                width: 1; height: 1
                visible: false
                active: DashboardState.activeScreenName !== ""
            }

            Rectangle {
                width: parent.width
                height: wxCol.implicitHeight + 20
                radius: 10
                color: Qt.rgba(Colors.color3.r, Colors.color3.g, Colors.color3.b, 0.08)
                border.color: Qt.rgba(Colors.color3.r, Colors.color3.g, Colors.color3.b, 0.25)
                border.width: 1

                Column {
                    id: wxCol
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                    spacing: 6

                    // current conditions already sit in the dashboard hero; this card
                    // only carries the forecast (was a duplicate temp/desc block)
                    Item {
                        width: parent.width; height: 16
                        Text {
                            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                            text: "FORECAST"
                            font.family: "Iosevka Nerd Font"; font.pixelSize: 11; font.letterSpacing: 1.4
                            color: Colors.muted
                        }
                        Text {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            text: "feels " + wxData.feelsLike
                            font.family: "Iosevka Nerd Font"; font.pixelSize: 11
                            color: Colors.muted
                        }
                    }

                    Rectangle { width: parent.width; height: 1; color: Qt.rgba(Colors.color3.r, Colors.color3.g, Colors.color3.b, 0.2) }

                    Repeater {
                        model: wxData.forecast
                        delegate: Item {
                            required property var modelData
                            width: wxCol.width; height: 26
                            Text {
                                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                text: modelData.day
                                font.family: "Iosevka Nerd Font"; font.pixelSize: 11
                                color: Colors.muted
                            }
                            Text {
                                anchors { left: parent.left; leftMargin: 30; verticalCenter: parent.verticalCenter }
                                text: modelData.icon
                                font.family: "Iosevka Nerd Font"; font.pixelSize: 12
                                color: Colors.foreground
                            }
                            Text {
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                text: modelData.high + "\u00B0/" + modelData.low + "\u00B0"
                                font.family: "Iosevka Nerd Font"; font.pixelSize: 11
                                color: Colors.color6
                            }
                        }
                    }
                }
            }

            // now playing - fills the column under the forecast so the tab has
            // no dead space; idle state keeps the card (and the layout) stable
            Rectangle {
                width: parent.width; height: 84; radius: 10
                color: Qt.lighter(Colors.background, 1.18)
                border.width: 1
                border.color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.06)

                Rectangle {
                    id: npArt
                    anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                    width: 64; height: 64; radius: 8
                    color: Qt.lighter(Colors.background, 1.4)
                    clip: true
                    Image {
                        anchors.fill: parent
                        source: MprisState.active ? MprisState.artUrl : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        visible: status === Image.Ready
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: !MprisState.active || MprisState.artUrl === ""
                        text: "\uF001"
                        font.family: "Iosevka Nerd Font"; font.pixelSize: 22
                        color: Colors.muted
                    }
                }
                Column {
                    anchors { left: npArt.right; leftMargin: 10; right: npBtn.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    spacing: 3
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        text: MprisState.active ? MprisState.title : "Nothing playing"
                        font.family: "Iosevka Nerd Font"; font.pixelSize: 12; font.bold: true
                        color: MprisState.active ? Colors.foreground : Colors.muted
                    }
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        visible: MprisState.active && MprisState.artist !== ""
                        text: MprisState.artist
                        font.family: "Iosevka Nerd Font"; font.pixelSize: 11
                        color: Colors.muted
                    }
                    Rectangle {
                        visible: MprisState.active && MprisState.duration > 0
                        width: parent.width; height: 3; radius: 1.5
                        color: Qt.lighter(Colors.background, 1.5)
                        Rectangle {
                            width: MprisState.duration > 0 ? parent.width * Math.min(1, MprisState.position / MprisState.duration) : 0
                            height: 3; radius: 1.5; color: Colors.color4
                            Behavior on width { NumberAnimation { duration: 800 } }
                        }
                    }
                }
                Rectangle {
                    id: npBtn
                    anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    width: 34; height: 34; radius: 17
                    visible: MprisState.active
                    color: npMa.containsMouse ? Qt.lighter(Colors.color4, 1.15) : Colors.color4
                    Text {
                        anchors.centerIn: parent
                        text: MprisState.playing ? "\uF04C" : "\uF04B"
                        font.family: "Iosevka Nerd Font"; font.pixelSize: 13
                        color: Colors.background
                    }
                    MouseArea { id: npMa; anchors.fill: parent; hoverEnabled: true; onClicked: MprisState.playPause() }
                }
            }
        }
    }
}
