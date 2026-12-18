import QtQuick
import Quickshell.Io
import Quickshell.Services.UPower
import "../../Theme"

Item {
    id: root
    property var barScreen
    width: 44; height: 44
    property bool   menuOpen: false
    // UPower (D-Bus events) instead of reading sysfs from a shell every 30 s
    readonly property var _dev: UPower.displayDevice
    readonly property bool   ready:  _dev !== null && _dev.ready && _dev.isLaptopBattery
    readonly property int    pct:    ready ? Math.round(_dev.percentage * 100) : 0
    readonly property string status: {
        if (!ready) return "Unknown"
        switch (_dev.state) {
        case UPowerDeviceState.Charging:      return "Charging"
        case UPowerDeviceState.FullyCharged:  return "Full"
        case UPowerDeviceState.PendingCharge: return "Not charging"
        default:                              return "Discharging"
        }
    }
    // "2 h 15 min left" / "45 min to full" (UPower's estimate)
    readonly property string timeLeft: {
        if (!ready) return ""
        const sec = status === "Charging" ? _dev.timeToFull : status === "Discharging" ? _dev.timeToEmpty : 0
        if (!(sec > 0)) return ""
        const h = Math.floor(sec / 3600), m = Math.round((sec % 3600) / 60)
        return (h > 0 ? h + " h " : "") + m + " min" + (status === "Charging" ? " to full" : " left")
    }
    readonly property string icon: {
        if (!ready) return "󰂑"
        if (status === "Charging")     return "󰂄"
        if (status === "Full")         return "󰁹"
        if (pct > 90) return "󰁹"; if (pct > 80) return "󰂂"; if (pct > 70) return "󰂁"
        if (pct > 60) return "󰂀"; if (pct > 50) return "󰁿"; if (pct > 40) return "󰁾"
        if (pct > 30) return "󰁽"; if (pct > 20) return "󰁼"; if (pct > 10) return "󰁻"
        return "󰁺"
    }
    readonly property color batColor: {
        if (!ready)                  return Colors.color8
        if (status === "Charging")   return Colors.color2
        if (pct <= 15)               return Colors.color1
        if (pct <= 30)               return Colors.color3
        return Colors.foreground
    }
    Text {
        anchors { centerIn: parent; verticalCenterOffset: -6 }
        text: root.icon
        font.family: "Iosevka Nerd Font"; font.pixelSize: 18
        color: root.batColor
        Behavior on color { ColorAnimation { duration: 300 } }
    }
    Text {
        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: 5 }
        text: root.ready ? root.pct + "%" : "?"
        font.pixelSize: 9; color: root.batColor
    }
    MouseArea {
        anchors.fill: parent; hoverEnabled: true
        onClicked: root.menuOpen = !root.menuOpen
        onEntered: TooltipState.show(
            (root.ready ? root.pct + "%" : "?") + "  ·  " + root.status
                + (root.timeLeft !== "" ? "  ·  " + root.timeLeft : ""),
            mapToGlobal(0, height / 2).y, root.barScreen)
        onExited: TooltipState.hide()
    }
    // ── Low-battery warnings (once per threshold crossing) ──────────
    property bool _warnedLow:  false
    property bool _warnedCrit: false
    onPctChanged: {
        const discharging = root.status !== "Charging" && root.status !== "Full"
        if (!discharging) { root._warnedLow = false; root._warnedCrit = false; return }
        if (pct <= 5 && !_warnedCrit) {
            _warnedCrit = true
            _notify.command = ["notify-send", "-u", "critical", "-i", "battery-caution",
                "Battery critical", pct + "% - suspending soon"]
            _notify.running = false; _notify.running = true
            _suspend.running = false; _suspend.running = true
        } else if (pct <= 15 && !_warnedLow) {
            _warnedLow = true
            _notify.command = ["notify-send", "-u", "critical", "-i", "battery-low",
                "Battery low", pct + "% - plug in soon"]
            _notify.running = false; _notify.running = true
        }
    }
    Process { id: _notify;  running: false }
    // 20s grace so the notification is seen; re-check status before sleeping
    Process { id: _suspend; running: false
        command: ["sh", "-c", "sleep 20; b=$(cat /sys/class/power_supply/BAT*/status | head -1); [ \"$b\" != Charging ] && loginctl suspend"] }
}
