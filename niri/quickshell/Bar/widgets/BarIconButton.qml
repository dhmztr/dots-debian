import QtQuick
import "../../Theme"

// Shared base for simple icon bar widgets: centered nerd-font glyph, optional
// small label underneath, hover color fade, tooltip. Covers the pattern
// Disk/Caffeine/PowerButton/Tailscale/etc each hand-wrote slightly differently.
// iconColor/hoverColor are full expressions (not just "idle vs hover") so a
// widget like Caffeine can keep its "on" indicator visible under hover too.
Item {
    id: root

    property var    barScreen
    property string icon: ""
    property int    iconSize: 18
    property color  iconColor: Colors.color8
    property color  hoverColor: Colors.color4
    property int    colorDuration: 150
    property string subText: ""          // optional small label below the icon (e.g. "42%")
    property string tooltipText: ""      // "" = no tooltip
    property bool   buttonEnabled: true

    signal clicked()

    width: 44; height: 44

    readonly property bool hovered: ma.containsMouse

    Text {
        anchors {
            centerIn: parent
            verticalCenterOffset: root.subText !== "" ? -6 : 0
        }
        text: root.icon
        font.family: Type.face
        font.pixelSize: root.iconSize
        color: root.hovered ? root.hoverColor : root.iconColor
        Behavior on color { ColorAnimation { duration: root.colorDuration } }
    }

    Text {
        visible: root.subText !== ""
        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: 5 }
        text: root.subText
        font.pixelSize: 9
        color: Colors.foreground
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.buttonEnabled
        onClicked: root.clicked()
        onEntered: if (root.tooltipText !== "") TooltipState.show(root.tooltipText, mapToGlobal(0, height / 2).y, root.barScreen)
        onExited: TooltipState.hide()
    }
}
