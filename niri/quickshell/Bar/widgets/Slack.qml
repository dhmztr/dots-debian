import QtQuick
import Quickshell
import "../../Theme"
import "../../Notifications"

// Slack button: icon (dimmed while Slack is not running), red badge with the
// number of Slack notifications since Slack last had focus. Click starts or
// brings up Slack. Hidden when Slack is not installed.
Item {
    id: root
    property var barScreen

    visible: SlackState.installed
    width: 44
    height: visible ? 44 : 0

    readonly property bool hovered: ma.containsMouse

    Image {
        id: icon
        anchors.centerIn: parent
        width: 20; height: 20
        readonly property string path: Quickshell.iconPath("slack", true)
        visible: path !== ""
        source: path
        sourceSize { width: 40; height: 40 }
        opacity: SlackState.running ? 1 : 0.4
    }
    Text {
        anchors.centerIn: parent
        visible: !icon.visible
        text: "\u{F04B1}" // md-slack
        font.family: Type.face; font.pixelSize: 18
        color: root.hovered ? Colors.color4 : SlackState.running ? Colors.foreground : Colors.color8
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    Rectangle {
        id: badge
        visible: SlackState.unread > 0
        anchors { right: parent.right; top: parent.top; rightMargin: 2; topMargin: 2 }
        height: 16; radius: 8
        width: Math.max(16, count.implicitWidth + 8)
        color: Colors.color1
        Text {
            id: count
            anchors.centerIn: parent
            text: SlackState.unread > 99 ? "99+" : String(SlackState.unread)
            font.family: Type.face; font.pixelSize: 9; font.bold: true
            color: Colors.background
        }
        // pop on every new message
        SequentialAnimation {
            id: pop
            NumberAnimation { target: badge; property: "scale"; from: 0.6; to: 1.15; duration: 160; easing.type: Easing.OutBack }
            NumberAnimation { target: badge; property: "scale"; to: 1; duration: 120 }
        }
        Connections {
            target: SlackState
            function onUnreadChanged() { if (SlackState.unread > 0) pop.restart() }
        }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        onClicked: SlackState.open()
        onEntered: TooltipState.show(
            SlackState.unread > 0
                ? "Slack: " + SlackState.unread + " new" + (SlackState.lastFrom ? " (" + SlackState.lastFrom + ")" : "")
                : SlackState.running ? "Slack" : "Slack (not running)",
            mapToGlobal(0, height / 2).y, root.barScreen)
        onExited: TooltipState.hide()
    }
}
