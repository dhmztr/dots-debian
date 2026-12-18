pragma Singleton
import QtQuick
import "."

// DEPRECATED alias for WmState, kept so the consumers written against the
// niri-only singleton keep working unchanged: ActiveWindow, Launcher,
// NotifState, OSD, PolkitDialog. New code uses WmState directly; the coupling
// this unpicks is written up in Theme/StateLayer.md.
QtObject {
    readonly property var workspaces:       WmState.workspaces
    readonly property var focusedWindow:    WmState.focusedWindow
    readonly property string focusedOutput: WmState.focusedOutput
    // Launcher iterates this map; it is the same object as WmState.windows,
    // so reads stay live even though the map is mutated in place
    readonly property var _windows:         WmState.windows
}
