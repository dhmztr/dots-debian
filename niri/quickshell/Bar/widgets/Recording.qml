import QtQuick
import "../../Theme"

// Red pulsing dot + elapsed time while `screenrec` runs; click stops and
// saves (same as pressing the recording key again). Hidden otherwise.
Item {
    id: root
    width: 44
    height: visible ? 44 : 0
    visible: RecState.active

    Column {
        anchors.centerIn: parent
        spacing: 2
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 12; height: 12; radius: 6
            color: Colors.color1
            SequentialAnimation on opacity {
                running: root.visible; loops: Animation.Infinite
                NumberAnimation { to: 0.25; duration: 700; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1;    duration: 700; easing.type: Easing.InOutSine }
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: RecState.clock
            font.family: Type.face; font.pixelSize: 9
            color: Colors.color1
        }
    }
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onClicked: RecState.stop()
        onEntered: TooltipState.show("Recording - click to stop", mapToGlobal(0, height / 2).y, null)
        onExited: TooltipState.hide()
    }
}
