import QtQuick
import "../Theme"
import Quickshell

// One window in the overview: its icon (or first letter) and its title.
Rectangle {
    id: chip

    property var win: null
    property bool accent: false
    signal activated()

    readonly property string appId: chip.win && chip.win.app_id ? chip.win.app_id : ""
    readonly property string label: {
        const t = chip.win && chip.win.title ? chip.win.title : ""
        if (t !== "") return t
        return chip.appId.includes(".") ? chip.appId.split(".").pop() : chip.appId
    }
    readonly property string icon: {
        if (chip.appId === "") return ""
        const last = chip.appId.split(".").pop().toLowerCase()
        for (const name of [chip.appId, chip.appId.toLowerCase(), last]) {
            const p = Quickshell.iconPath(name, true)
            if (p) return p
        }
        return ""
    }

    implicitHeight: 26
    height: implicitHeight
    radius: 8
    color: hover.hovered ? Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.1)
                         : Qt.rgba(Colors.foreground.r, Colors.foreground.g, Colors.foreground.b, 0.04)
    Behavior on color { ColorAnimation { duration: Space.fast } }

    Row {
        anchors { fill: parent; leftMargin: 6; rightMargin: 6 }
        spacing: 6
        Item {
            anchors.verticalCenter: parent.verticalCenter
            width: 16; height: 16
            Image {
                anchors.fill: parent
                visible: chip.icon !== ""
                source: chip.icon
                sourceSize { width: 32; height: 32 }
                smooth: true
            }
            Text {
                anchors.centerIn: parent
                visible: chip.icon === ""
                text: chip.label === "" ? "?" : chip.label.charAt(0).toUpperCase()
                font { family: Type.face; pixelSize: Type.xs; bold: true }
                color: Colors.muted
            }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 22
            text: chip.label
            elide: Text.ElideRight
            font { family: Type.face; pixelSize: Type.sm }
            color: chip.accent ? Colors.foreground : Colors.muted
        }
    }

    HoverHandler { id: hover }
    MouseArea {
        anchors.fill: parent
        onClicked: chip.activated()
    }
}
