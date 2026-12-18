pragma Singleton
import QtQuick
import "../../Theme"

// Per-app playback volumes for the dashboard mixer, straight from PipeWire
// (AudioState.streams): appears/disappears and updates live, no pw-dump.
QtObject {
    id: root

    readonly property var streams: AudioState.streams.filter(n => n.audio).map(n => ({
        id: n.id,
        label: AudioState.streamLabel(n),
        volume: Math.round(n.audio.volume * 100),
        muted: n.audio.muted
    }))
    readonly property bool loading: false

    function _node(id) { return AudioState.streams.find(n => n.id === id) || null }

    function refresh() {}   // kept for callers; the list is always live
    function setVolume(id, v) {
        const n = _node(id)
        if (n && n.audio) n.audio.volume = Math.max(0, Math.min(150, v)) / 100
    }
    function toggleMute(id) {
        const n = _node(id)
        if (n && n.audio) n.audio.muted = !n.audio.muted
    }
}
