pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root
    property string _raw: ""

    // crossfade duration when the wallust palette changes (wallpaper switch)
    property int transitionMs: 450

    // last successfully parsed palette: a read that lands mid-write (wallust /
    // the contrast fixer rewriting the file) must not flash the fallback colours
    property var _d: ({})
    on_RawChanged: {
        try {
            const d = JSON.parse(_raw)
            if (d && (d.special || d.colors)) _d = d
        } catch (e) {}
    }

    readonly property FileView _watcher: FileView {
        path: Quickshell.env("HOME") + "/.cache/wallust/colors.json"
        watchChanges: true
        onTextChanged: root._raw = root._watcher.text()
    }
    property Timer _colorPoll: Timer {
        // fallback only: WallpaperSection calls Colors.reload() the instant wallust
        // finishes, so this just catches out-of-band changes (CLI wallust) slowly
        interval: 2000; running: true; repeat: true
        onTriggered: {
            root._watcher.reload()
            const t = root._watcher.text()
            if (t) root._raw = t
        }
    }
    // Re-read the palette immediately (called right after wallust finishes, so
    // the swap is instant instead of waiting for the poll or a missed inotify).
    function reload() {
        root._watcher.reload()
        const t = root._watcher.text()
        if (t) root._raw = t
    }

    Component.onCompleted: root._raw = root._watcher.text()

    // Bindings still track colors.json; the Behaviors animate each change so the
    // whole UI crossfades to the new palette instead of snapping.
    property color background: _d.special ? _d.special.background : "#0a0a0a"
    property color foreground: _d.special ? _d.special.foreground : "#d4d4d4"
    property color cursor:     _d.special ? _d.special.cursor     : "#d4d4d4"
    property color color0:  _d.colors ? _d.colors.color0  : "#1c1c1c"
    property color color1:  _d.colors ? _d.colors.color1  : "#e0161e"
    property color color2:  _d.colors ? _d.colors.color2  : "#8a9a86"
    property color color3:  _d.colors ? _d.colors.color3  : "#b89a7a"
    property color color4:  _d.colors ? _d.colors.color4  : "#c42a30"
    property color color5:  _d.colors ? _d.colors.color5  : "#8a4a4e"
    property color color6:  _d.colors ? _d.colors.color6  : "#9a9a9a"
    property color color7:  _d.colors ? _d.colors.color7  : "#d4d4d4"
    property color color8:  _d.colors ? _d.colors.color8  : "#4a4a4a"
    property color color9:  _d.colors ? _d.colors.color9  : "#ff3b3f"
    property color color10: _d.colors ? _d.colors.color10 : "#a3b39f"
    property color color11: _d.colors ? _d.colors.color11 : "#d1b391"
    property color color12: _d.colors ? _d.colors.color12 : "#d13a3f"
    property color color13: _d.colors ? _d.colors.color13 : "#a8676b"
    property color color14: _d.colors ? _d.colors.color14 : "#b8b8b8"
    property color color15: _d.colors ? _d.colors.color15 : "#f0f0f0"

    // secondary text (labels, dates, captions). An opaque mix of fg/bg instead
    // of color8: color8 sits too close to the background on most palettes and
    // left secondary text at ~2:1 contrast.
    readonly property color muted: Qt.rgba(foreground.r * 0.6 + background.r * 0.4,
                                           foreground.g * 0.6 + background.g * 0.4,
                                           foreground.b * 0.6 + background.b * 0.4, 1)

    Behavior on background { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutQuad } }
    Behavior on foreground { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutQuad } }
    Behavior on cursor     { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutQuad } }
    Behavior on color0  { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutQuad } }
    Behavior on color1  { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutQuad } }
    Behavior on color2  { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutQuad } }
    Behavior on color3  { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutQuad } }
    Behavior on color4  { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutQuad } }
    Behavior on color5  { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutQuad } }
    Behavior on color6  { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutQuad } }
    Behavior on color7  { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutQuad } }
    Behavior on color8  { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutQuad } }
    Behavior on color9  { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutQuad } }
    Behavior on color10 { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutQuad } }
    Behavior on color11 { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutQuad } }
    Behavior on color12 { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutQuad } }
    Behavior on color13 { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutQuad } }
    Behavior on color14 { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutQuad } }
    Behavior on color15 { ColorAnimation { duration: root.transitionMs; easing.type: Easing.InOutQuad } }
}
