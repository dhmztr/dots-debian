//@ pragma UseQApplication
//@ pragma IconTheme Papirus-Dark
// IconTheme: themed icons (launcher, tray) resolve from the same theme as GTK apps
import QtQuick
import Quickshell
import "./Bar"
import "./Bar/Dashboard"
import "./Launcher"
import "./Notifications"
import "./OSD"
import "./FileManager"
import "./Lock"
import "./Polkit"
import "./Help"
import "./Overview"

ShellRoot {
    Variants {
        model: Quickshell.screens
        Bar {}
    }
    Variants {
        model: Quickshell.screens
        TooltipOverlay {}
    }
    Variants {
        model: Quickshell.screens
        PowerMenu {}
    }
    Variants {
        model: Quickshell.screens
        NotifWindow {}
    }
    Variants {
        model: Quickshell.screens
        OSD {}
    }
    Launcher {}
    QuickRun {}
    FileManager {}
    LockScreen {}
    PolkitDialog {}
    Help {}
    Overview {}
}
