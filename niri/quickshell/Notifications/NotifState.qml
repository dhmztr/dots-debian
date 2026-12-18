pragma Singleton
import QtQuick
import "../Theme"
import Quickshell.Services.Notifications

QtObject {
    id: root
    property var items: []
    property var history: []
    // output with the focused workspace (shared niri event stream, no polling)
    readonly property string focusedScreen: NiriState.focusedOutput
    property bool dnd: false
    signal changed()

    readonly property NotificationServer _server: NotificationServer {
        keepOnReload: true
        onNotification: function(notif) {
            if (root.dnd) { try { notif.close() } catch(_) {}; return }
            const entry = {
                id:        notif.id,
                appName:   notif.appName  || "Notification",
                appIcon:   notif.appIcon  || "",
                image:     notif.image    || "",
                summary:   notif.summary  || "",
                body:      notif.body     || "",
                timeout:   (notif.expireTimeout > 0) ? notif.expireTimeout : 5000,
                createdAt: Date.now(),
                timestamp: new Date().toLocaleTimeString([], {hour: '2-digit', minute: '2-digit'}),
                screen:    root.focusedScreen,
                _ref:      notif
            }
            root.items = root.items.concat([entry])
            root.history = [entry].concat(root.history)
            root.changed()
        }
    }

    function remove(id) {
        const entry = root.items.find(n => n.id === id)
        if (entry) { try { entry._ref.close() } catch(_) {} }
        root.items = root.items.filter(n => n.id !== id)
        root.changed()
    }
    function removeFromHistory(id) { root.history = root.history.filter(n => n.id !== id) }
    function clearHistory() { root.history = [] }
}
