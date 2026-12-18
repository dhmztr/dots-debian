pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import "../../Theme"

// YT Music client - browse/search via qs-ytmusic.py (ytmusicapi),
// playback via headless mpv (+mpris script → bar controls work).
Item {
    id: root
    visible: false; width: 0; height: 0

    property bool configured: false
    property bool loading:    false
    property string error:    ""
    property var  playlists:  []
    property var  songs:      []
    property string nowId:    ""

    readonly property string _script: Quickshell.env("HOME") + "/.config/niri/quickshell/scripts/qs-ytmusic.py"

    // ── playback volume ──────────────────────────────────────────────────
    // The same PipeWire stream volume the dashboard's app mixer drives
    // (AppVolState), narrowed to this player's own node. Set on the node, not
    // through mpv's IPC, so it reads back live and survives a track change:
    // mpv's own `volume` property would reset with a new file, and nothing
    // would tell the slider it had.
    readonly property string audioClientName: "qs-ytmusic"
    readonly property var _volNode: AudioState.streams.find(n => {
        const p = n.properties || {}
        return String(p["application.name"] || "") === root.audioClientName
    }) || null
    // true only while this player actually has a stream on the graph: the
    // slider has nothing to act on before the first track starts
    readonly property bool hasAudio: root._volNode !== null
    readonly property int volume: root._volNode && root._volNode.audio
        ? Math.round(root._volNode.audio.volume * 100) : 0
    readonly property bool audioMuted: root._volNode && root._volNode.audio
        ? root._volNode.audio.muted : false

    function setVolume(v) {
        const n = root._volNode
        // same 0..150 range the app mixer allows, so the two agree on the node
        if (n && n.audio) n.audio.volume = Math.max(0, Math.min(150, v)) / 100
    }
    function toggleAudioMute() {
        const n = root._volNode
        if (n && n.audio) n.audio.muted = !n.audio.muted
    }

    function checkStatus() { _run(["status"]) }
    function search(q)     { if (q.trim() !== "") _run(["search", q]) }
    function getPlaylists(){ _run(["playlists"]) }
    function getPlaylist(id){ _run(["playlist", id]) }
    function getLiked()    { _run(["liked"]) }

    function _run(args) {
        root.error = ""
        root.loading = true
        _proc.running = false
        _proc.command = ["python3", _script].concat(args)
        _proc._cmd = args[0]
        _proc.running = true
    }

    // the tracks currently queued in mpv (for the Queue tab)
    property var queue: []
    // per-user runtime dir, not world-writable /tmp
    readonly property string _ipc: Quickshell.env("XDG_RUNTIME_DIR") + "/qs-mpv-ipc.sock"

    // Play queue starting at index; mpv+mpris exposes prev/next/pause to the bar.
    function playQueue(list, index) {
        // Premium quality: web_music client + cookies.txt (qs-ytmusic.py cookies)
        // + PO tokens from the bgutil-pot container via the yt-dlp plugin.
        const cookies = Quickshell.env("HOME") + "/.config/qs-ytmusic/cookies.txt"
        const args = ["mpv", "--no-video", "--no-terminal",
                      // own PipeWire client name, so the dashboard's YT Music
                      // volume slider can find THIS stream. Without it the node
                      // is just "mpv", indistinguishable from any other mpv the
                      // principal has playing (configuration.nix installs one
                      // with the mpris script for general playback).
                      "--audio-client-name=" + root.audioClientName,
                      "--input-ipc-server=" + root._ipc,
                      "--ytdl-raw-options=cookies=" + cookies + ",extractor-args=youtube:player_client=web_music",
                      "--playlist-start=" + index]
        for (const t of list)
            args.push("https://music.youtube.com/watch?v=" + t.id)
        // a running mpv is replaced: its exit must not clear the new queue
        root._replacing = _player.running
        _player.running = false
        root.queue = list.slice()
        root.nowId = list[index] ? list[index].id : ""
        _player.command = args
        _player.running = true
    }

    // Add a track to the running queue (mpv IPC). Starts playback if idle.
    function enqueue(t) {
        if (root.nowId === "" || !_player.running) { root.playQueue([t], 0); return }
        _mpvCmd({ command: ["loadfile", "https://music.youtube.com/watch?v=" + t.id, "append-play"] })
        root.queue = root.queue.concat([t])
    }
    readonly property Process _ipcProc: Process {}
    function _mpvCmd(obj) {
        _ipcProc.running = false
        _ipcProc.command = ["python3", "-c",
            "import socket,sys\ns=socket.socket(socket.AF_UNIX)\ntry:\n s.connect(sys.argv[1]); s.sendall((sys.argv[2]+chr(10)).encode())\nexcept OSError: pass",
            root._ipc, JSON.stringify(obj)]
        _ipcProc.running = true
    }

    function stop() { _player.running = false; root.nowId = ""; root.queue = [] }

    // ── mpv-targeted transport (independent from the bar's generic MPRIS) ──
    // State comes from mpv's MPRIS object on D-Bus (mpris script) instead of a
    // playerctl poll every 2 s.
    readonly property var _mpv: {
        if (root.nowId === "") return null
        for (const p of Mpris.players.values)
            if (p.dbusName.startsWith("org.mpris.MediaPlayer2.mpv")) return p
        return null
    }
    readonly property string mpvStatus: !_mpv ? ""
        : _mpv.playbackState === MprisPlaybackState.Playing ? "Playing"
        : _mpv.playbackState === MprisPlaybackState.Paused ? "Paused" : "Stopped"
    readonly property string mpvTitle:  _mpv ? (_mpv.trackTitle || "") : ""
    readonly property string mpvArtist: _mpv ? (_mpv.trackArtist || "") : ""
    readonly property string mpvArt:    _mpv ? (_mpv.trackArtUrl || "") : ""
    readonly property real mpvDuration: _mpv && _mpv.lengthSupported ? _mpv.length : 0
    property real mpvPosition: 0
    // MPRIS does not signal position during playback: refresh while playing
    Timer {
        interval: 1000; repeat: true; triggeredOnStart: true
        running: root.mpvStatus === "Playing"
        onTriggered: root.mpvPosition = root._mpv && root._mpv.positionSupported ? root._mpv.position : 0
    }

    function playPause() { if (_mpv) _mpv.togglePlaying() }
    function next()      { if (_mpv && _mpv.canGoNext) _mpv.next() }
    // >10s into the track → restart it; otherwise jump to the previous track
    function previous() {
        if (root.mpvPosition > 10) seek(0)
        else if (_mpv && _mpv.canGoPrevious) _mpv.previous()
    }
    function seek(sec) {
        root.mpvPosition = Math.max(0, sec)
        if (_mpv && _mpv.canSeek) _mpv.position = root.mpvPosition
    }

    // Loop: None -> Track -> Playlist -> None
    property string loopMode: "None"
    function cycleLoop() {
        root.loopMode = root.loopMode === "None" ? "Track"
                      : root.loopMode === "Track" ? "Playlist" : "None"
        if (_mpv && _mpv.loopSupported)
            _mpv.loopState = root.loopMode === "Track" ? MprisLoopState.Track
                           : root.loopMode === "Playlist" ? MprisLoopState.Playlist : MprisLoopState.None
    }

    readonly property Process _proc: Process {
        property string _cmd: ""
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false
                let data
                try { data = JSON.parse(this.text) } catch (e) { root.error = "bad response"; return }
                if (data && data.error !== undefined) { root.error = data.error; return }
                if (_proc._cmd === "status")         root.configured = data.configured === true
                else if (_proc._cmd === "playlists") root.playlists = data
                else                                  root.songs = data
            }
        }
    }

    // mpv gone (queue ended / killed): clear the now-playing state, unless
    // playQueue is replacing it (the new mpv starts right after this exit)
    property bool _replacing: false
    readonly property Process _player: Process {
        onExited: {
            if (root._replacing) { root._replacing = false; return }
            root.nowId = ""; root.queue = []; root.mpvPosition = 0
        }
    }

    Component.onCompleted: checkStatus()
}
