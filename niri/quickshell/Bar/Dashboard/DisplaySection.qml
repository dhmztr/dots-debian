import QtQuick
import "../../Theme"

// Per-output scale, night-light schedule/temperature, wallust palette
// override. Plumbing already lived in SettingsState (no UI since the old
// Settings tab was removed) - this just exposes it again.
Item {
    id: root
    property color accent: Colors.color4

    component Stepper: Row {
        id: stepRoot
        property string label: ""
        property string value: ""
        signal dec()
        signal inc()
        width: parent ? parent.width : 0
        height: 28
        Text {
            width: stepRoot.width * 0.42
            anchors.verticalCenter: parent.verticalCenter
            text: stepRoot.label; color: Colors.muted
            font.family: "Iosevka Nerd Font"; font.pixelSize: 12
        }
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10
            Rectangle {
                width: 22; height: 22; radius: 6; color: Qt.lighter(Colors.background, 1.4)
                Text { anchors.centerIn: parent; text: ""; color: Colors.foreground; font.pixelSize: 11 }
                MouseArea { anchors.fill: parent; onClicked: stepRoot.dec() }
            }
            Text {
                width: 70; horizontalAlignment: Text.AlignHCenter
                anchors.verticalCenter: parent.verticalCenter
                text: stepRoot.value; color: Colors.foreground
                font.family: "Iosevka Nerd Font"; font.pixelSize: 12
            }
            Rectangle {
                width: 22; height: 22; radius: 6; color: Qt.lighter(Colors.background, 1.4)
                Text { anchors.centerIn: parent; text: ""; color: Colors.foreground; font.pixelSize: 11 }
                MouseArea { anchors.fill: parent; onClicked: stepRoot.inc() }
            }
        }
    }

    Component.onCompleted: SettingsState.refreshOutputs()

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
                width: parent.width; spacing: 6
                Text { text: "OUTPUTS"; color: Colors.muted; font.pixelSize: 10; font.bold: true }
                Repeater {
                    model: SettingsState.outputs
                    delegate: Column {
                        required property var modelData
                        width: col.width; spacing: 2
                        Text { text: modelData.name; color: Colors.foreground; font.family: "Iosevka Nerd Font"; font.pixelSize: 12 }
                        Stepper {
                            label: "Scale"
                            value: Math.round(modelData.scale * 100) + "%"
                            onDec: SettingsState.setOutputScale(modelData.name, Math.max(1.0, modelData.scale - 0.25))
                            onInc: SettingsState.setOutputScale(modelData.name, Math.min(2.5, modelData.scale + 0.25))
                        }
                    }
                }
                Text {
                    visible: SettingsState.outputs.length === 0
                    text: "no outputs reported yet"; color: Colors.muted; font.pixelSize: 11
                }
            }

            Column {
                width: parent.width; spacing: 6
                Text { text: "NIGHT LIGHT"; color: Colors.muted; font.pixelSize: 10; font.bold: true }
                Row {
                    width: parent.width; height: 28
                    Text {
                        width: parent.width * 0.42
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Active now"; color: Colors.muted
                        font.family: "Iosevka Nerd Font"; font.pixelSize: 12
                    }
                    Rectangle {
                        width: 46; height: 22; radius: 11
                        anchors.verticalCenter: parent.verticalCenter
                        color: NightLight.active ? root.accent : Qt.lighter(Colors.background, 1.4)
                        Rectangle {
                            width: 18; height: 18; radius: 9
                            anchors.verticalCenter: parent.verticalCenter
                            x: NightLight.active ? parent.width - width - 2 : 2
                            color: Colors.background
                            Behavior on x { NumberAnimation { duration: 120 } }
                        }
                        MouseArea { anchors.fill: parent; onClicked: NightLight.toggle() }
                    }
                }
                Stepper {
                    label: "Starts"
                    value: String(SettingsState.nightStart).padStart(2, "0") + ":00"
                    onDec: SettingsState.setNightSchedule((SettingsState.nightStart + 23) % 24, SettingsState.nightEnd)
                    onInc: SettingsState.setNightSchedule((SettingsState.nightStart + 1) % 24, SettingsState.nightEnd)
                }
                Stepper {
                    label: "Ends"
                    value: String(SettingsState.nightEnd).padStart(2, "0") + ":00"
                    onDec: SettingsState.setNightSchedule(SettingsState.nightStart, (SettingsState.nightEnd + 23) % 24)
                    onInc: SettingsState.setNightSchedule(SettingsState.nightStart, (SettingsState.nightEnd + 1) % 24)
                }
                Stepper {
                    label: "Temperature"
                    value: SettingsState.nightTemp + "K"
                    onDec: SettingsState.setNightTemp(Math.max(2500, SettingsState.nightTemp - 500))
                    onInc: SettingsState.setNightTemp(Math.min(6500, SettingsState.nightTemp + 500))
                }
            }

            Column {
                width: parent.width; spacing: 6
                Text { text: "WALLUST PALETTE"; color: Colors.muted; font.pixelSize: 10; font.bold: true }
                Row {
                    width: parent.width; height: 28
                    Text {
                        width: parent.width * 0.6
                        anchors.verticalCenter: parent.verticalCenter
                        text: SettingsState.wallustPalette !== "" ? SettingsState.wallustPalette : "auto (from wallpaper)"
                        color: Colors.foreground
                        font.family: "Iosevka Nerd Font"; font.pixelSize: 12
                        elide: Text.ElideRight
                    }
                    Rectangle {
                        visible: SettingsState.wallustPalette !== ""
                        anchors.verticalCenter: parent.verticalCenter
                        width: 70; height: 22; radius: 6
                        color: Qt.lighter(Colors.background, 1.4)
                        Text { anchors.centerIn: parent; text: "Reset"; color: Colors.foreground; font.pixelSize: 11 }
                        MouseArea { anchors.fill: parent; onClicked: SettingsState.setWallustPalette("") }
                    }
                }
            }
        }
    }
}
