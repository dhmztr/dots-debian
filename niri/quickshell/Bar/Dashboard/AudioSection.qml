import QtQuick
import "../../Theme"

// Output/input device pickers (SettingsState.sinks/sources - already computed
// live from PipeWire, just never had a UI after the old Settings tab went
// away) and the mic-loopback toggle. Per-app output routing (move one app's
// audio to a specific device) needs a tool this system doesn't have yet
// (PipeWire's own QML API only exposes read-only link info) - left out
// rather than built on a shell-out that might not be there.
Item {
    id: root
    property color accent: Colors.color4

    component DeviceRow: Rectangle {
        property string label: ""
        property bool active: false
        width: parent ? parent.width : 0
        height: 32; radius: 8
        color: active ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.18) : "transparent"
        signal picked()
        Row {
            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
            spacing: 8
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: parent.parent.active ? "" : ""
                color: parent.parent.active ? root.accent : Colors.muted
                font.family: "Iosevka Nerd Font"; font.pixelSize: 13
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: parent.parent.label; color: Colors.foreground
                font.family: "Iosevka Nerd Font"; font.pixelSize: 12
                elide: Text.ElideRight
                width: parent.parent.width - 30
            }
        }
        MouseArea { anchors.fill: parent; onClicked: parent.picked() }
    }

    Flickable {
        anchors.fill: parent
        contentHeight: col.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            width: parent.width
            spacing: 14

            Column {
                width: parent.width; spacing: 2
                Text { text: "OUTPUT DEVICE"; color: Colors.muted; font.pixelSize: 10; font.bold: true }
                Repeater {
                    model: SettingsState.sinks
                    delegate: DeviceRow {
                        required property var modelData
                        label: modelData.name; active: modelData.active
                        onPicked: SettingsState.setDefaultSink(modelData.id)
                    }
                }
            }

            Column {
                width: parent.width; spacing: 2
                Text { text: "INPUT DEVICE"; color: Colors.muted; font.pixelSize: 10; font.bold: true }
                Repeater {
                    model: SettingsState.sources
                    delegate: DeviceRow {
                        required property var modelData
                        label: modelData.name; active: modelData.active
                        onPicked: SettingsState.setDefaultSource(modelData.id)
                    }
                }
            }

            Column {
                width: parent.width; spacing: 6
                Text { text: "MIC"; color: Colors.muted; font.pixelSize: 10; font.bold: true }
                Row {
                    width: parent.width; height: 28
                    Text {
                        width: parent.width * 0.7
                        anchors.verticalCenter: parent.verticalCenter
                        text: "EasyEffects loopback (denoise + autotune)"; color: Colors.muted
                        font.family: "Iosevka Nerd Font"; font.pixelSize: 11
                        wrapMode: Text.Wrap
                    }
                    Rectangle {
                        width: 46; height: 22; radius: 11
                        anchors.verticalCenter: parent.verticalCenter
                        color: SettingsState.micLoopback ? root.accent : Qt.lighter(Colors.background, 1.4)
                        Rectangle {
                            width: 18; height: 18; radius: 9
                            anchors.verticalCenter: parent.verticalCenter
                            x: SettingsState.micLoopback ? parent.width - width - 2 : 2
                            color: Colors.background
                            Behavior on x { NumberAnimation { duration: 120 } }
                        }
                        MouseArea { anchors.fill: parent; onClicked: SettingsState.toggleMicLoopback() }
                    }
                }
            }
        }
    }
}
