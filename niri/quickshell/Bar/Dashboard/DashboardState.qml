pragma Singleton
import QtQuick

QtObject {
    id: root
    property string activeScreenName: ""
    property string volPanelScreen:   ""

    function show(screenName) {
        if (SettingsState.gamingMode) return
        _hideTimer.stop()
        root.activeScreenName = screenName
    }

    function scheduleHide() {
        _hideTimer.restart()
    }

    function showVolPanel(screenName) {
        if (SettingsState.gamingMode) return
        if (root.activeScreenName === screenName) return
        _volHideTimer.stop()
        root.volPanelScreen = screenName
    }

    function scheduleHideVolPanel() {
        _volHideTimer.restart()
    }

    // gaming mode flipped on (settings load or IPC): drop whatever is open at once,
    // rather than waiting on show()/showVolPanel() no-ops to simply stop reopening it
    property Connections _gamingWatch: Connections {
        target: SettingsState
        function onGamingModeChanged() {
            if (!SettingsState.gamingMode) return
            root._hideTimer.stop();    root.activeScreenName = ""
            root._volHideTimer.stop(); root.volPanelScreen   = ""
        }
    }

    // tight close so quick exits feel responsive
    property Timer _hideTimer: Timer {
        interval: 160
        onTriggered: root.activeScreenName = ""
    }

    property Timer _volHideTimer: Timer {
        // 220ms grace for diagonal mouse drift between panels
        interval: 220
        onTriggered: root.volPanelScreen = ""
    }
}
