import QtQuick
import Quickshell.Io
import "../../Theme"

Item {
    width: 44; height: 44
    Text {
        anchors.centerIn: parent
        text: "\uF306" // nf-linux-debian
        font.family: "Iosevka Nerd Font"; font.pixelSize: 22
        color: ma.containsMouse ? Colors.color9 : Colors.color4
        Behavior on color { ColorAnimation { duration: 150 } }
    }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: terminal.running = true }
    Process { id: terminal; command: ["wezterm", "start", "--always-new-process", "--", "fish", "-C", "fastfetch"] }
}
