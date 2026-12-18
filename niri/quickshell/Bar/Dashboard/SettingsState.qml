pragma Singleton
import QtQuick
import QtCore
import Quickshell.Io
import "../../Theme"
import "../../Notifications"

// Persisted GUI settings + the live commands that apply them. Storage lives in a
// non-home-manager path (~/.config/qs-settings/settings.json) because the managed
// configs (~/.config/quickshell, niri, wallust) are immutable Nix store symlinks.
// Everything is applied at runtime via PipeWire/gammastep/niri msg/wallust and
// re-applied on startup from the JSON, rather than by editing any config file.
QtObject {
    id: root

    readonly property string _home: StandardPaths.writableLocation(StandardPaths.HomeLocation).toString().replace(/^file:\/\//, "")
    readonly property string _dir:  _home + "/.config/qs-settings"
    readonly property string _path: _dir + "/settings.json"

    // ── persisted settings (defaults mirror today's hardcoded behaviour) ──
    property int    nightTemp:   4000   // gammastep colour temperature (K)
    property int    nightStart:  18     // auto night-light on  at this hour
    property int    nightEnd:    6      // auto night-light off at this hour
    property bool   micLoopback: false  // pw-loopback to easyeffects_source
    property bool   dndPersist:  false  // remember NotifState.dnd across sessions
    property bool   skullCalm:   false  // lock screen skull without the scream
    property bool   dndValue:    false  // last dnd state (restored when dndPersist)
    property string defaultSink: ""     // PipeWire node.name of the default sink (stable across reboots)
    property string wallustPalette: ""  // "" = use wallust.toml default
    property var    outputScales: ({})  // { "eDP-1": 2.0, "HDMI-A-1": 1.0 }
    property var    usedTabs:     []    // tab indices ever opened - only these get background-warmed on startup
    property int    lockTimeoutMin: 10  // minutes idle before qs-lock fires (swayidle, respawned on change)
    property bool   gamingMode:   false // dashboard/volume-panel edge triggers suppressed, TriggerStrip input-dead

    // ── live-read lists for the pickers (not persisted) ──
    // [{ id, name, active }] - live from PipeWire (AudioState)
    readonly property var sinks: AudioState.sinks.map(n => ({
        id: String(n.id),
        name: n.description || n.nickname || n.name,
        active: n === AudioState.sink
    }))
    readonly property var sources: AudioState.sources.map(n => ({
        id: String(n.id),
        name: n.description || n.nickname || n.name,
        active: n === AudioState.mic
    }))
    property var outputs: []   // [{ name, scale }]

    property bool _loaded: false

    // ---- load ---------------------------------------------------------------
    property FileView _fv: FileView {
        path: root._path
        onLoaded:      { root._ingest(root._fv.text()); root._afterLoad() }
        onLoadFailed:  root._afterLoad()   // no file yet: keep defaults, still apply
    }

    function _ingest(txt) {
        if (!txt) return
        var d
        try { d = JSON.parse(txt) } catch (e) { return }
        if (d.nightTemp    !== undefined) nightTemp    = d.nightTemp
        if (d.nightStart   !== undefined) nightStart   = d.nightStart
        if (d.nightEnd     !== undefined) nightEnd     = d.nightEnd
        if (d.micLoopback  !== undefined) micLoopback  = d.micLoopback
        if (d.dndPersist   !== undefined) dndPersist   = d.dndPersist
        if (d.dndValue     !== undefined) dndValue     = d.dndValue
        if (d.defaultSink  !== undefined) defaultSink  = d.defaultSink
        if (d.wallustPalette !== undefined) wallustPalette = d.wallustPalette
        if (d.skullCalm    !== undefined) skullCalm    = d.skullCalm
        if (d.outputScales !== undefined) outputScales = d.outputScales
        if (d.usedTabs     !== undefined) usedTabs     = d.usedTabs
        if (d.lockTimeoutMin !== undefined) lockTimeoutMin = d.lockTimeoutMin
        if (d.gamingMode    !== undefined) gamingMode    = d.gamingMode
    }

    function _afterLoad() {
        root._loaded = true
        refreshSinks()
        refreshOutputs()
        applyAll()
    }

    // ---- save (write via a shell that never interpolates data into the script) ----
    property Process _writeProc: Process { running: false }
    property Timer _saveDebounce: Timer {
        interval: 300; repeat: false
        onTriggered: {
            var obj = {
                nightTemp: root.nightTemp, nightStart: root.nightStart, nightEnd: root.nightEnd,
                micLoopback: root.micLoopback, dndPersist: root.dndPersist, dndValue: root.dndValue,
                skullCalm: root.skullCalm,
                defaultSink: root.defaultSink, wallustPalette: root.wallustPalette,
                outputScales: root.outputScales,
                usedTabs: root.usedTabs,
                lockTimeoutMin: root.lockTimeoutMin,
                gamingMode: root.gamingMode
            }
            // dir/json passed as $1/$2 - never spliced into the script text
            root._writeProc.command = ["sh", "-c",
                'mkdir -p "$1" && printf "%s" "$2" > "$1/settings.json"',
                "_", root._dir, JSON.stringify(obj, null, 2)]
            root._writeProc.running = false
            root._writeProc.running = true
        }
    }
    function save() { if (root._loaded) root._saveDebounce.restart() }

    // ---- apply-on-startup ---------------------------------------------------
    function applyAll() {
        if (defaultSink !== "")  _applySink(defaultSink)
        _applyLoopback(micLoopback)
        _applyScales(outputScales)
        if (wallustPalette !== "") _applyWallust(wallustPalette)
        _applyLockTimeout(lockTimeoutMin)
        if (dndPersist) NotifState.dnd = dndValue
        // touchpad: only read the state. The kernel inhibit survives shell
        // restarts and resets on reboot, so re-applying a saved "off" at start
        // could only ever disable the touchpad behind the user's back (e.g. a
        // stale value saved while the switch had no permission).
        _runTouchpad("status")
    }

    // mirror NotifState.dnd into storage while persistence is enabled
    property Connections _dndWatch: Connections {
        target: NotifState
        function onDndChanged() {
            if (root.dndPersist) { root.dndValue = NotifState.dnd; root.save() }
        }
    }

    // ---- audio: default sink ------------------------------------------------
    function refreshSinks() {}   // the list is live (PipeWire events)

    function setDefaultSink(id) {
        const n = AudioState.sinks.find(x => String(x.id) === String(id))
        if (!n) return
        defaultSink = n.name
        AudioState.setDefaultSink(n)
        save()
    }
    // saved sink -> preferred default once PipeWire knows it. Older settings
    // stored the numeric node id, which changes every boot; those are ignored.
    function _applySink(name) {
        const n = AudioState.sinks.find(x => x.name === name)
        if (n) AudioState.setDefaultSink(n)
        else root._pendingSink = name
    }
    property string _pendingSink: ""
    property Connections _sinkWatch: Connections {
        target: AudioState
        function onSinksChanged() {
            if (root._pendingSink === "") return
            const n = AudioState.sinks.find(x => x.name === root._pendingSink)
            if (n) { root._pendingSink = ""; AudioState.setDefaultSink(n) }
        }
    }

    // ---- audio: default source (input device) -------------------------------
    function setDefaultSource(id) {
        const n = AudioState.sources.find(x => String(x.id) === String(id))
        if (n) AudioState.setDefaultSource(n)
    }

    // ---- night light (applied by the NightLight singleton) -------------------
    function setNightTemp(t)        { nightTemp = t; save() }
    function setNightSchedule(s, e) { nightStart = s; nightEnd = e; save() }

    // ---- touchpad (kernel input inhibit via qs-touchpad.sh) -------------------
    // live state: "on" | "off" | "none" (no touchpad found) | "noperm" (udev
    // rule missing - rebuild needed) | "" (not read yet)
    property string touchpad: ""
    property Process _tpProc: Process {
        running: false
        stdout: StdioCollector { onStreamFinished: root.touchpad = this.text.trim() }
    }
    function _runTouchpad(arg) {
        root._tpProc.command = ["sh", root._home + "/.config/niri/quickshell/scripts/qs-touchpad.sh", arg]
        root._tpProc.running = false; root._tpProc.running = true
    }
    // the niri keybind can flip it behind our back: re-read when the tab shows
    function refreshTouchpad() { _runTouchpad("status") }
    function setTouchpadOff(off) {
        touchpad = off ? "off" : "on"          // optimistic; corrected by the script
        _runTouchpad(off ? "off" : "on")
    }

    // ---- mic loopback -------------------------------------------------------
    property Process _loopOn:  Process { command: ["sh","-c","pw-loopback --capture-props='node.target=easyeffects_source' >/dev/null 2>&1 &"]; running: false }
    property Process _loopOff: Process { command: ["pkill","-f","pw-loopback"]; running: false }
    function toggleMicLoopback() {
        micLoopback = !micLoopback
        _applyLoopback(micLoopback)
        save()
    }
    function _applyLoopback(on) {
        if (on) { root._loopOn.running = false; root._loopOn.running = true }
        else    { root._loopOff.running = false; root._loopOff.running = true }
    }

    // ---- dnd persistence ----------------------------------------------------
    function setDndPersist(on) { dndPersist = on; if (on) dndValue = NotifState.dnd; save() }
    function setSkullCalm(on)  { skullCalm = on; save() }

    // ---- gaming mode: dashboard/vol-panel edge triggers off, flipped by niri keybind ----
    function setGamingMode(on)  { gamingMode = on; save() }
    function toggleGamingMode() { setGamingMode(!root.gamingMode) }

    readonly property IpcHandler _gamingIpc: IpcHandler {
        target: "gaming"
        function on(): void     { root.setGamingMode(true) }
        function off(): void    { root.setGamingMode(false) }
        function toggle(): void { root.toggleGamingMode() }
    }

    // ---- power: idle-lock timeout (swayidle, spawned fixed at niri startup) --
    // config.kdl hardcodes 600s at spawn-at-startup; this kills and respawns
    // swayidle with the chosen timeout instead, same "runtime override on top
    // of the immutable Nix config" pattern as the other settings here.
    property Process _idleRespawn: Process { running: false }
    function setLockTimeout(min) { lockTimeoutMin = min; _applyLockTimeout(min); save() }
    function _applyLockTimeout(min) {
        root._idleRespawn.command = ["sh", "-c",
            'pkill -f "swayidle -w" 2>/dev/null; sleep 0.2; ' +
            'exec swayidle -w timeout "$1" qs-lock before-sleep qs-lock lock qs-lock',
            "_", String(Math.max(1, min) * 60)]
        root._idleRespawn.running = false
        root._idleRespawn.running = true
    }

    // ---- dashboard tab warm-cache: only ever-opened tabs get pre-built -----
    function markTabUsed(i) {
        if (usedTabs.indexOf(i) !== -1) return
        usedTabs = usedTabs.concat([i])
        save()
    }

    // ---- display: per-output scale via niri IPC -----------------------------
    property Process _outList: Process {
        command: ["niri", "msg", "-j", "outputs"]
        running: false
        stdout: StdioCollector { onStreamFinished: root._parseOutputs(this.text) }
    }
    property Process _outSet: Process { running: false }

    function refreshOutputs() { root._outList.running = false; root._outList.running = true }

    function _parseOutputs(txt) {
        var out = []
        try {
            var d = JSON.parse(txt)
            for (var name in d) {
                var o = d[name]
                var scale = (o.logical && o.logical.scale) ? o.logical.scale : 1.0
                out.push({ name: name, scale: scale })
            }
        } catch (e) { return }
        root.outputs = out
    }
    function setOutputScale(name, scale) {
        // new object ref so the change actually notifies bindings (mutating the
        // same ref in place does not trigger a QML property update)
        var m = Object.assign({}, outputScales); m[name] = scale; outputScales = m
        _applyScale(name, scale)
        save()
        // no refetch: niri reflows logical positions on a scale change, and a
        // refresh mid-interaction makes the control jump. UI reads outputScales.
    }
    function _applyScale(name, scale) {
        var m = {}; m[name] = scale
        _applyScales(m)
    }
    // all outputs in one process: restarting _outSet per output would kill the
    // previous `niri msg` before it ran, so only the last output got its scale
    function _applyScales(scales) {
        var args = []
        for (var name in scales) args.push(name, String(scales[name]))
        if (args.length === 0) return
        root._outSet.command = ["sh", "-c",
            'while [ $# -ge 2 ]; do niri msg output "$1" scale "$2"; shift 2; done',
            "_"].concat(args)
        root._outSet.running = false; root._outSet.running = true
    }

    // ---- appearance: hand-edited palette (writes wallust's colors.json) ------
    // The written file is the persistence: Colors reads it on start, it survives
    // reboot, and a wallpaper switch naturally overwrites it via wallust.
    property Process _palWrite: Process { running: false; onExited: Colors.reload() }
    function applyCustomPalette(obj) {
        // obj = { special:{background,foreground,cursor}, colors:{color0..15} }
        root._palWrite.command = ["sh","-c",'printf "%s" "$2" > "$1"',
            "_", root._home + "/.cache/wallust/colors.json", JSON.stringify(obj, null, 2)]
        root._palWrite.running = false; root._palWrite.running = true
    }

    // ---- appearance: wallust palette override (re-run on current wallpaper) --
    property Process _wallust: Process { running: false; onExited: Colors.reload() }
    function setWallustPalette(p) {
        wallustPalette = p
        _applyWallust(p)
        save()
    }
    function _applyWallust(p) {
        // resolve the live wallpaper from awww, then re-theme with the chosen palette
        // after wallust, run the contrast fixer: it lifts low-contrast accents
        // vs the background (softdark makes them unreadable) and patches
        // colors.json; Colors.reload() (onExited above) repaints the dashboard
        root._wallust.command = ["sh","-c",
            'wp=$(awww query 2>/dev/null | grep -oP "image: \\K.*" | head -1); ' +
            '[ -n "$wp" ] && wallust run "$wp" --palette "$1"; ' +
            'qs-contrast',
            "_", p]
        root._wallust.running = false; root._wallust.running = true
    }
}
