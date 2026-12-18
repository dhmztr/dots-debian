import QtQuick
import "../../Theme"

// Screen sharing / camera indicator: an app has a video source open in
// PipeWire (OBS excluded). Live from AudioState, no pw-dump poll.
Item {
    id: root; width: 44; height: 44; visible: isSharing
    readonly property bool isSharing: AudioState.sharing
    Text {
        anchors.centerIn: parent; text: "󰐊"
        font.family: "Iosevka Nerd Font"; font.pixelSize: 18; color: Colors.color1
    }
}
