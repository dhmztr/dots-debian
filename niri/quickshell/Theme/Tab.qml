pragma Singleton
import QtQuick
import "."

QtObject {
    // per-tab identity - accent + display name + nerd-font icon
    function accent(i) {
        return [
            Colors.color4,   // 0 Controls - blue
            Colors.color6,   // 1 Media - teal
            Colors.color5,   // 2 Wallpapers - pink
            Colors.color3,   // 3 Inbox - yellow
            Colors.color1,   // 4 Display - red
            Colors.color2,   // 5 Power - green
            Colors.color6    // 6 Audio - teal
        ][i] || Colors.color4
    }
    function name(i) {
        return ["CONTROLS", "MEDIA", "WALLPAPERS", "INBOX", "DISPLAY", "POWER", "AUDIO"][i] || ""
    }
    function icon(i) {
        return ["", "", "", "", "", "", ""][i] || ""
    }
}
