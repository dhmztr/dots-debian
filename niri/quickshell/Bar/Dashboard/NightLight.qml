pragma Singleton
import QtQuick
import Quickshell.Io

// Night light: one shared state for every screen, driven by the Settings
// schedule (SettingsState.nightStart/End) with a manual override.
//
// The tint is held by a long-running `gammastep -m wayland` (niri's
// wlr-gamma-control). The old approach set the ramp once over DRM
// (`gammastep -m drm -O`) and exited, so niri silently dropped the tint on
// any output reconfigure: the output-scale apply at shell start, the
// 60/240Hz switch on AC plug, DPMS off after idle, suspend/resume. The
// shell still believed it was on and never re-applied it. A wayland client
// keeps the ramp for as long as it runs and niri re-applies it after each
// modeset.
QtObject {
    id: root

    // effective state (what the Dashboard toggle shows)
    readonly property bool active: _override !== null ? _override : _scheduled

    // null = follow the schedule; true/false = manual choice, kept until the
    // schedule itself flips (next start/end hour), then dropped
    property var  _override: null
    property bool _scheduled: false

    function toggle() { root._override = !root.active }

    function _inWindow() {
        const h = new Date().getHours()
        const s = SettingsState.nightStart, e = SettingsState.nightEnd
        if (s === e) return false
        // window may wrap past midnight (start > end), e.g. 18 -> 6
        return s < e ? (h >= s && h < e) : (h >= s || h < e)
    }
    function _tick() {
        const s = root._inWindow()
        if (s !== root._scheduled) {
            root._scheduled = s
            root._override = null
        }
    }

    readonly property Timer _clock: Timer {
        interval: 30000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: root._tick()
    }
    // schedule edited in Settings: re-evaluate now, not at the next tick
    readonly property Connections _sched: Connections {
        target: SettingsState
        function onNightStartChanged() { root._scheduled = root._inWindow() }
        function onNightEndChanged()   { root._scheduled = root._inWindow() }
    }

    // ---- the process holding the tint --------------------------------------
    // clear leftovers once (a previous shell's gammastep, or a DRM ramp set by
    // the old one-shot approach) before the first start
    property bool _ready: false
    readonly property Process _cleanup: Process {
        command: ["sh", "-c", "pkill -x gammastep; gammastep -m drm -x >/dev/null 2>&1; true"]
        running: true
        onExited: root._ready = true
    }

    readonly property bool _want: root._ready && root.active
    on_WantChanged: root._sync()

    readonly property Process _gs: Process {
        // fixed temperature in continuous mode (-l 0:0 -t T:T), no fade (-r);
        // the process stays alive and keeps the gamma ramp applied
        command: ["gammastep", "-m", "wayland", "-r", "-l", "0:0",
                  "-t", SettingsState.nightTemp + ":" + SettingsState.nightTemp]
        running: false
        // died while it should be on (niri restarted, gamma-control refused):
        // retry instead of silently staying untinted
        onExited: if (root._want) root._retry.restart()
    }
    readonly property Timer _retry: Timer {
        interval: 3000
        onTriggered: root._sync()
    }

    function _sync() {
        if (root._want) {
            if (!root._gs.running) root._gs.running = true
        } else {
            root._retry.stop()
            root._gs.running = false
        }
    }

    // temperature slider: restart with the new value (debounced drag)
    readonly property Connections _temp: Connections {
        target: SettingsState
        function onNightTempChanged() { if (root._want) root._tempDebounce.restart() }
    }
    readonly property Timer _tempDebounce: Timer {
        interval: 250
        onTriggered: {
            if (!root._want) return
            root._gs.running = false
            root._gs.running = true
        }
    }
}
