pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// Audio state from PipeWire itself (Quickshell.Services.Pipewire): default
// sink volume/mute, mic mute, output devices, per-app streams and what is
// capturing video. Updates arrive as events; this replaces wpctl / pw-dump /
// qs-appvol.py / qs-micmute.sh processes that ran every 2-3 s.
QtObject {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink

    // mute the *physical* mic EasyEffects captures from, so muting silences the
    // hardware (the default source is the EE virtual node, which apps using the
    // raw mic bypass); default source when EasyEffects is not configured
    property string _eeInput: ""
    readonly property FileView _eeDb: FileView {
        path: Quickshell.env("HOME") + "/.config/easyeffects/db/easyeffectsrc"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const m = text().match(/^inputDevice=(.*)$/m)
            root._eeInput = m ? m[1].trim() : ""
        }
        onLoadFailed: root._eeInput = ""
    }
    readonly property var mic: {
        if (root._eeInput !== "")
            for (const n of Pipewire.nodes.values)
                if (n.name === root._eeInput) return n
        return Pipewire.defaultAudioSource
    }

    // output devices (not app streams), for the settings picker
    readonly property var sinks: Pipewire.nodes.values.filter(n => n.audio && n.isSink && !n.isStream)
    // input devices (mics), for the settings picker - distinct from `mic`
    // above, which is whichever one EasyEffects/the default currently captures
    readonly property var sources: Pipewire.nodes.values.filter(n => n.audio && n.isSource && !n.isStream)
    // apps playing audio, for the per-app mixer
    readonly property var streams: Pipewire.nodes.values.filter(n => n.audio && n.isSink && n.isStream)
    // video sources opened by apps (screen sharing / camera); OBS excluded
    readonly property var _videoNodes: Pipewire.nodes.values.filter(n => (n.type & PwNodeType.Video) && (n.type & PwNodeType.Source))

    // volume/mute/properties are only live on tracked nodes
    readonly property PwObjectTracker _tracker: PwObjectTracker {
        objects: [root.sink, root.mic].filter(n => n).concat(root.streams, root._videoNodes)
    }

    readonly property bool ready: sink !== null && sink.audio !== null
    readonly property int  volume:   ready ? Math.round(sink.audio.volume * 100) : 0
    readonly property bool muted:    ready ? sink.audio.muted : false
    readonly property bool micMuted: mic && mic.audio ? mic.audio.muted : false

    readonly property bool sharing: _videoNodes.some(n => {
        const app = String((n.properties || {})["application.name"] || "").toLowerCase()
        return app !== "" && app.indexOf("obs") < 0
    })

    function setVolume(v) { if (ready) sink.audio.volume = Math.max(0, Math.min(150, v)) / 100 }
    function toggleMute()    { if (ready) sink.audio.muted = !sink.audio.muted }
    function toggleMicMute() { if (mic && mic.audio) mic.audio.muted = !mic.audio.muted }
    function setDefaultSink(node) { if (node) Pipewire.preferredDefaultAudioSink = node }
    function setDefaultSource(node) { if (node) Pipewire.preferredDefaultAudioSource = node }

    function streamLabel(n) {
        const p = n.properties || {}
        return String(p["application.name"] || p["media.name"] || n.description || n.name || "app")
    }
}
