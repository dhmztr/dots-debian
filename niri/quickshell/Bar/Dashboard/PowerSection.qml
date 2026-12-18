import QtQuick
import Quickshell.Services.UPower
import "../../Theme"

// Battery detail, power-profile picker (mirrors the bar's power menu), and
// the idle-lock timeout (new - was hardcoded in niri's config.kdl, no
// runtime control existed anywhere before this tab).
Item {
    id: root
    property color accent: Colors.color4

    readonly property var _dev: UPower.displayDevice
    readonly property bool  ready: _dev !== null && _dev.ready && _dev.isLaptopBattery
    readonly property int   pct:   ready ? Math.round(_dev.percentage * 100) : 0
    readonly property string status: {
        if (!ready) return "Unknown"
        switch (_dev.state) {
        case UPowerDeviceState.Charging:     return "Charging"
        case UPowerDeviceState.FullyCharged: return "Full"
        case UPowerDeviceState.PendingCharge: return "Not charging"
        default: return "Discharging"
        }
    }
    readonly property string timeLeft: {
        if (!ready) return "-"
        const sec = status === "Charging" ? _dev.timeToFull : status === "Discharging" ? _dev.timeToEmpty : 0
        if (!(sec > 0)) return "-"
        const h = Math.floor(sec / 3600), m = Math.round((sec % 3600) / 60)
        return (h > 0 ? h + "h " : "") + m + "m"
    }

    readonly property string profileId:
        PowerProfiles.profile === PowerProfile.PowerSaver  ? "power-saver"
      : PowerProfiles.profile === PowerProfile.Performance ? "performance" : "balanced"
    function setProfile(id) {
        PowerProfiles.profile = id === "power-saver" ? PowerProfile.PowerSaver
                              : id === "performance" ? PowerProfile.Performance : PowerProfile.Balanced
    }

    component Row2: Row {
        property string k: ""
        property string v: ""
        width: parent ? parent.width : 0; height: 26
        Text { width: parent.width * 0.5; anchors.verticalCenter: parent.verticalCenter; text: parent.k; color: Colors.muted; font.family: "Iosevka Nerd Font"; font.pixelSize: 12 }
        Text { anchors.verticalCenter: parent.verticalCenter; text: parent.v; color: Colors.foreground; font.family: "Iosevka Nerd Font"; font.pixelSize: 12 }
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
                Text { text: "BATTERY"; color: Colors.muted; font.pixelSize: 10; font.bold: true }
                Row2 { k: "Charge"; v: root.ready ? root.pct + "%" : "no battery" }
                Row2 { k: "Status"; v: root.status }
                Row2 { k: "Time left"; v: root.timeLeft }
            }

            Column {
                width: parent.width; spacing: 6
                Text { text: "POWER PROFILE"; color: Colors.muted; font.pixelSize: 10; font.bold: true }
                Row {
                    width: parent.width; spacing: 8
                    Repeater {
                        model: [
                            { id: "power-saver", label: "Saver" },
                            { id: "balanced", label: "Balanced" },
                            { id: "performance", label: "Performance" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            width: (col.width - 16) / 3; height: 28; radius: 8
                            color: root.profileId === modelData.id ? root.accent : Qt.lighter(Colors.background, 1.4)
                            Text {
                                anchors.centerIn: parent; text: modelData.label
                                color: root.profileId === modelData.id ? Colors.background : Colors.foreground
                                font.family: "Iosevka Nerd Font"; font.pixelSize: 11
                            }
                            MouseArea { anchors.fill: parent; onClicked: root.setProfile(modelData.id) }
                        }
                    }
                }
            }

            Column {
                width: parent.width; spacing: 6
                Text { text: "IDLE"; color: Colors.muted; font.pixelSize: 10; font.bold: true }
                Row {
                    width: parent.width; height: 28
                    Text {
                        width: parent.width * 0.5
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Lock after"; color: Colors.muted
                        font.family: "Iosevka Nerd Font"; font.pixelSize: 12
                    }
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10
                        Rectangle {
                            width: 22; height: 22; radius: 6; color: Qt.lighter(Colors.background, 1.4)
                            Text { anchors.centerIn: parent; text: ""; color: Colors.foreground; font.pixelSize: 11 }
                            MouseArea { anchors.fill: parent; onClicked: SettingsState.setLockTimeout(Math.max(1, SettingsState.lockTimeoutMin - 1)) }
                        }
                        Text {
                            width: 50; horizontalAlignment: Text.AlignHCenter
                            anchors.verticalCenter: parent.verticalCenter
                            text: SettingsState.lockTimeoutMin + " min"; color: Colors.foreground
                            font.family: "Iosevka Nerd Font"; font.pixelSize: 12
                        }
                        Rectangle {
                            width: 22; height: 22; radius: 6; color: Qt.lighter(Colors.background, 1.4)
                            Text { anchors.centerIn: parent; text: ""; color: Colors.foreground; font.pixelSize: 11 }
                            MouseArea { anchors.fill: parent; onClicked: SettingsState.setLockTimeout(Math.min(60, SettingsState.lockTimeoutMin + 1)) }
                        }
                    }
                }
            }
        }
    }
}
