import QtQuick
import "../../Theme"

Item {
    id: root
    property var barScreen
    width: 44; height: 52
    // left monitor (HDMI-A-2) shows the date, the other one the time; a click
    // swaps
    property bool showDate: !!barScreen && barScreen.name === "HDMI-A-2"
    property date currentTime: new Date()
    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.currentTime = new Date() }
    Column {
        anchors.centerIn: parent; spacing: 0
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.showDate ? Qt.formatDate(root.currentTime,"dd") : Qt.formatTime(root.currentTime,"hh")
            font.family: "Iosevka Nerd Font"; font.pixelSize: 16; font.bold: true
            color: Colors.color6 // hour / day in grey, minutes / month in red
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.showDate ? Qt.formatDate(root.currentTime,"MM") : Qt.formatTime(root.currentTime,"mm")
            font.family: "Iosevka Nerd Font"; font.pixelSize: 16; font.bold: true
            color: Colors.color4
        }
    }
    MouseArea {
        anchors.fill: parent; hoverEnabled: true
        onClicked: root.showDate = !root.showDate
        onEntered: TooltipState.show(
            Qt.formatDate(root.currentTime, "dddd, d MMMM yyyy"),
            mapToGlobal(0, height / 2).y, root.barScreen)
        onExited: TooltipState.hide()
    }
}
