import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.UPower
import "../Theme"
import "./widgets"

PanelWindow {
    id: root

    required property var modelData
    screen: modelData

    anchors { left: true; top: true; bottom: true }
    // floating bar: 56px pill inset 8px from the screen edge (drawn inside the
    // surface rather than via layer margins so the exclusive zone stays exact)
    readonly property int _inset: 8
    readonly property int _barW: 56 + _inset
    exclusiveZone: _barW
    // fixed width: nothing on the bar widens it (that made the bar shake)
    implicitWidth: _barW

    WlrLayershell.layer: WlrLayer.Top

    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"

    // soft shadow + rounded pill
    Rectangle {
        x: root._inset - 2; y: root._inset + 2; width: 56 + 4; height: parent.height - 2 * root._inset
        radius: 18; color: Qt.rgba(0, 0, 0, 0.18)
    }
    Rectangle {
        x: root._inset; y: root._inset; width: 56; height: parent.height - 2 * root._inset
        radius: 16
        color: Colors.background
        border.width: 1
        border.color: Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.06)
    }

    Item {
        id: barContent
        x: root._inset; y: root._inset; width: 56; height: parent.height - 2 * root._inset
        opacity: 0
        Component.onCompleted: startupAnim.start()
        NumberAnimation { id: startupAnim; target: barContent; property: "opacity"; from: 0; to: 1; duration: 500; easing.type: Easing.OutCubic }

        Column {
            anchors { top: parent.top; horizontalCenter: parent.horizontalCenter; topMargin: 8 }
            spacing: 4
            Cachy {}
            Clock { barScreen: root.modelData }
            Calendar { barWindow: root; barScreen: root.modelData }
            Recording {}
            GamingMode {}
        }

        Column {
            anchors { centerIn: parent }
            spacing: 4
            Mpris {}
            // this output's workspaces
            Workspaces { barScreen: root.modelData }
            ActiveWindow { barScreen: root.modelData }
        }

        Column {
            anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: 8 }
            spacing: 4
            Slack           { barScreen: root.modelData }
            TrayWidget      { barWindow: root; barScreen: root.modelData }
            PowerButton     { barScreen: root.modelData }
        }
    }

}
