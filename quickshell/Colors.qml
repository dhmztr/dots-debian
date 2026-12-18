pragma Singleton
import QtQuick

// black with grey/red accents, same values as theme/colors.json,
// wezterm/wezterm.lua and wal/colors-wal.vim. Names kept from the old palette
// so the widgets did not change: red = errors, purple = main accent.
QtObject {
    readonly property color background: "#0a0a0a"
    readonly property color surface:    "#161616"
    readonly property color foreground: "#d4d4d4"
    readonly property color muted:      "#7a7a7a"
    readonly property color red:        "#e0161e"
    readonly property color cyan:       "#9a9a9a"
    readonly property color yellow:     "#b89a7a"
    readonly property color blue:       "#8a4a4e"
    readonly property color purple:     "#c42a30"
    readonly property color rose:       "#a8676b"

    readonly property string font: "Iosevka Nerd Font"
}
