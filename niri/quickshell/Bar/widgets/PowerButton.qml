import QtQuick
import "../../Theme"

BarIconButton {
    id: root
    icon: "\uF011"
    iconSize: 16
    iconColor: Colors.color8
    hoverColor: Colors.color1
    colorDuration: 200
    onClicked: PowerState.toggle(root.barScreen ? root.barScreen.name : "")
}
