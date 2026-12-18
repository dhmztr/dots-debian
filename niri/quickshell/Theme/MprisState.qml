pragma Singleton
import QtQuick
import Quickshell.Services.Mpris

// Now-playing state for the bar widget and the dashboard, straight from MPRIS
// over D-Bus (Quickshell.Services.Mpris). Replaces a `playerctl` process every
// 2 s: metadata and play state now update the moment the player changes them.
QtObject {
    id: root

    // the player to show: one that is playing, else a paused one, else any
    readonly property var _player: {
        const ps = Mpris.players.values
        let paused = null
        for (const p of ps) {
            if (p.playbackState === MprisPlaybackState.Playing) return p
            if (!paused && p.playbackState === MprisPlaybackState.Paused) paused = p
        }
        return paused || (ps.length > 0 ? ps[0] : null)
    }

    readonly property string status: !_player ? "Stopped"
        : _player.playbackState === MprisPlaybackState.Playing ? "Playing"
        : _player.playbackState === MprisPlaybackState.Paused ? "Paused" : "Stopped"
    readonly property string title:  _player && _player.trackTitle ? _player.trackTitle : "Nothing playing"
    readonly property string artist: _player ? (_player.trackArtist || "") : ""
    readonly property string album:  _player ? (_player.trackAlbum || "") : ""
    readonly property string artUrl: _player ? (_player.trackArtUrl || "") : ""
    readonly property string player: _player ? (_player.identity || "") : ""
    readonly property real duration: _player && _player.lengthSupported ? _player.length : 0
    property real position: 0
    readonly property bool active:  status === "Playing" || status === "Paused"
    readonly property bool playing: status === "Playing"

    // MPRIS does not signal position changes during playback; refresh it once a
    // second only while something plays (no process involved)
    readonly property Timer _pos: Timer {
        interval: 1000; repeat: true; triggeredOnStart: true
        running: root.playing
        onTriggered: root._syncPosition()
    }
    function _syncPosition() {
        root.position = root._player && root._player.positionSupported ? root._player.position : 0
    }
    on_PlayerChanged: _syncPosition()
    onStatusChanged: _syncPosition()

    function playPause() { if (_player && _player.canTogglePlaying) _player.togglePlaying() }
    function previous()  { if (_player && _player.canGoPrevious) _player.previous() }
    function next()      { if (_player && _player.canGoNext) _player.next() }
}
