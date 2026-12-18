import QtQuick
import "../../Theme"
import "../Dashboard"

Item {
    id: root
    width: 44; height: 44

    property bool   menuOpen:    false
    // unpaired devices found by discovery (BlueZ via NetworkState)
    readonly property var scannedDevs: NetworkState.scannedDevs
    property bool   scanning:    false
    property string busyMAC:     ""

    // discovery while "scan" is on, for 30 s at most
    onScanningChanged: NetworkState.setScanning(scanning)
    Timer { interval: 30000; running: root.scanning; onTriggered: root.scanning = false }
    onMenuOpenChanged: if (!menuOpen) root.scanning = false

    // the spinner ends once BlueZ reports the change (or the 20 s timeout)
    Connections { target: NetworkState; function onPairedDevsChanged() { root.busyMAC = "" } }
    Connections { target: NetworkState; function onLastBtErrorChanged() { if (NetworkState.lastBtError !== "") root.busyMAC = "" } }

    function toggleBluetooth() { NetworkState.toggleBluetooth() }
    function connectDevice(mac)    { root.busyMAC = mac; NetworkState.connectDevice(mac) }
    function disconnectDevice(mac) { root.busyMAC = mac; NetworkState.disconnectDevice(mac) }
    function pairDevice(mac)       { root.busyMAC = mac; NetworkState.pairDevice(mac) }
    function removeDevice(mac)     { root.busyMAC = mac; NetworkState.removeDevice(mac) }

    Text {
        anchors.centerIn: parent
        text: root.busyMAC !== ""      ? "\u{F0772}"
            : !NetworkState.btOn       ? "\u{F00B2}"
            : NetworkState.btConn      ? "\u{F00B1}"
            :                            "\u{F00AF}"
        font.family: "Iosevka Nerd Font"; font.pixelSize: 18
        color: root.busyMAC !== ""     ? Colors.color3
             : !NetworkState.btOn      ? Colors.color8
             : NetworkState.btConn     ? Colors.color4
             :                           Colors.foreground
        Behavior on color { ColorAnimation { duration: 150 } }
        RotationAnimator on rotation {
            from: 0; to: 360; duration: 1200; loops: Animation.Infinite
            running: root.busyMAC !== ""
        }
    }
    // Gaming mode swallows the click rather than hiding the widget: the bar
    // still reads normally, nothing pops open over a fullscreen game.
    MouseArea {
        anchors.fill: parent
        onClicked: if (!SettingsState.gamingMode) root.menuOpen = !root.menuOpen
    }
    // and anything already open closes the moment it is switched on
    Connections {
        target: SettingsState
        function onGamingModeChanged() { if (SettingsState.gamingMode) root.menuOpen = false }
    }
}
