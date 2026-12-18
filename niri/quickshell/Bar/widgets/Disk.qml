import QtQuick
import Quickshell.Io
import "../../Theme"

BarIconButton {
    id: root
    readonly property real diskPercent: SysState.diskPct   // qs-sysd stream
    icon: "󰋊"
    iconSize: 18
    colorDuration: 200
    subText: Math.round(diskPercent) + "%"
    iconColor: diskPercent > 90 ? Colors.color1 : diskPercent > 70 ? Colors.color3 : Colors.color2
    hoverColor: Colors.color4
    tooltipText: "Disk  " + Math.round(diskPercent) + "%  ·  click for btop"
    onClicked: btopProc.running = true
    Process { id: btopProc; command: ["sh", "-c", "wezterm start --always-new-process --class btop -- btop"] }
}
