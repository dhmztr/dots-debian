import QtQuick
import "../../Theme"

Item {
    id: root
    width: 44
    height: windowTitle !== "" ? 80 : 0
    clip: true
    Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

    property var    barScreen
    // focused window from the shared niri event stream (no polling)
    readonly property string windowFullId: {
        const w = NiriState.focusedWindow
        return w && w.app_id ? w.app_id : ""
    }
    // last segment of reverse-domain ids (com.mitchellh.ghostty -> ghostty)
    readonly property string windowTitle: windowFullId.includes(".")
        ? windowFullId.split(".").pop() : windowFullId

    Text {
        anchors.centerIn: parent
        text: root.windowTitle
        font.family: "Iosevka Nerd Font"; font.pixelSize: 10
        color: Colors.muted
        rotation: 270
        width: 72
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignHCenter
    }

    MouseArea {
        anchors.fill: parent; hoverEnabled: true
        onEntered: if (root.windowFullId !== "")
            TooltipState.show(root.windowFullId, mapToGlobal(0, height / 2).y, root.barScreen)
        onExited: TooltipState.hide()
    }
}
