import QtQuick
import Quickshell
import "../../Theme"
import "../Dashboard"

// Calendar button: click opens a month calendar next to the bar (a popup
// window, so the bar itself never changes width). Click again, or move the
// pointer off the popup, to close it.
Item {
    id: root
    property var barWindow
    property var barScreen
    width: 44; height: 44

    property bool open: false
    property real popupY: 0
    readonly property bool hovered: ma.containsMouse

    Text {
        anchors.centerIn: parent
        text: "\uF073" // fa-calendar
        font.family: Type.face; font.pixelSize: 18
        color: root.open || root.hovered ? Colors.color4 : Colors.color8
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        onClicked: { root.popupY = root.mapToItem(null, 0, 0).y; root.open = !root.open; TooltipState.hide() }
        onEntered: if (!root.open) TooltipState.show(
            Qt.formatDate(new Date(), "dddd, d MMMM yyyy"),
            mapToGlobal(0, height / 2).y, root.barScreen)
        onExited: TooltipState.hide()
    }

    // close shortly after the pointer leaves the popup (not the button)
    Timer { id: closeTimer; interval: 600; onTriggered: root.open = false }

    PopupWindow {
        visible: root.open && !!root.barWindow
        anchor.window: root.barWindow
        anchor.rect.x: root.barWindow ? root.barWindow.width : 0
        anchor.rect.y: root.popupY
        implicitWidth: 300
        implicitHeight: box.height
        color: "transparent"

        Rectangle {
            id: box
            width: parent.width
            height: cal.height + 28
            radius: 14
            color: Colors.background
            border.width: 1
            border.color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.08)

            CalendarWidget {
                id: cal
                x: 14; y: 14
                width: parent.width - 28
            }

            HoverHandler {
                onHoveredChanged: hovered ? closeTimer.stop() : closeTimer.restart()
            }
        }
    }
}
