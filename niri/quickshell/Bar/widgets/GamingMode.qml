import QtQuick
import "../../Theme"
import "../Dashboard"

// Static dot + "GAME" label while SettingsState.gamingMode is on, so the
// principal never has to wonder why the dashboard/vol-panel edge triggers
// went dead - this is the one visible sign the suppression is active.
// No click action: it is a status light, not a control. The niri keybind
// flips gaming mode; clicking it here would make the on/off gesture split.
Item {
    id: root
    width: 44
    height: visible ? 44 : 0
    visible: SettingsState.gamingMode

    Column {
        anchors.centerIn: parent
        spacing: 2
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 12; height: 12; radius: 6
            color: Colors.color2
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "GAME"
            font.family: Type.face; font.pixelSize: 8; font.bold: true
            color: Colors.color2
        }
    }
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onEntered: TooltipState.show("Gaming mode - dashboard & vol panel off", mapToGlobal(0, height / 2).y, null)
        onExited: TooltipState.hide()
    }
}
