pragma Singleton
import QtQuick
import Quickshell.Io

// CPU / RAM / disk / GPU / temperature / load / uptime for the bar and the
// dashboard Performance tab, from one long-lived `qs-sysd` (Rust, tools/
// qs-tools) printing a JSON line every 2 s. Replaces per-widget timers that
// re-read /proc and spawned df / cat / sh.
QtObject {
    id: root

    property real cpuPct: 0
    property real ramPct: 0
    property real ramUsedGiB: 0
    property real ramTotalGiB: 0
    property real diskPct: 0
    property real diskUsedGiB: 0
    property real diskSizeGiB: 0
    property real gpuPct: 0          // AMD iGPU busy %
    property bool gpuReady: false
    property int  tempC: -1          // CPU package, -1 = unknown
    property string dgpu: ""         // NVIDIA runtime PM: "active" | "suspended" | ""
    property string loadAvg: "-- -- --"
    property string uptimeStr: "--"

    readonly property string ramLabel: ramUsedGiB.toFixed(1) + " / " + ramTotalGiB.toFixed(1) + " GiB"
    readonly property string diskLabel: diskUsedGiB.toFixed(0) + " / " + diskSizeGiB.toFixed(0) + " GiB"

    function _apply(line) {
        let d
        try { d = JSON.parse(line) } catch (e) { return }
        root.cpuPct = d.cpu
        root.ramUsedGiB = d.ramUsed / 1048576
        root.ramTotalGiB = d.ramTotal / 1048576
        root.ramPct = d.ramTotal > 0 ? d.ramUsed / d.ramTotal * 100 : 0
        root.diskUsedGiB = d.diskUsed / 1073741824
        root.diskSizeGiB = d.diskSize / 1073741824
        root.diskPct = d.diskSize > 0 ? d.diskUsed / d.diskSize * 100 : 0
        root.gpuReady = d.gpu >= 0
        root.gpuPct = Math.max(0, d.gpu)
        root.tempC = d.temp
        root.dgpu = d.dgpu
        root.loadAvg = d.load.map(x => x.toFixed(2)).join(" ")
        let s = d.uptime
        const days = Math.floor(s / 86400); s %= 86400
        const h = Math.floor(s / 3600); s %= 3600
        root.uptimeStr = (days > 0 ? days + "d " : "") + h + "h " + Math.floor(s / 60) + "m"
    }

    readonly property Process _proc: Process {
        command: ["qs-sysd", "2"]
        running: true
        stdout: SplitParser { onRead: line => root._apply(line) }
        onExited: root._restart.start()     // crashed / killed: try again
    }
    readonly property Timer _restart: Timer {
        interval: 5000
        onTriggered: root._proc.running = true
    }
}
