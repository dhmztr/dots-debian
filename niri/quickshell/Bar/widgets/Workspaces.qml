pragma ComponentBehavior: Bound
import QtQuick
import "../../Theme"

// Workspaces under niri: the ones that BELONG to this bar's output, as dots,
// with a pill gliding to the one the output is SHOWING, and - when that
// workspace tiles scrolling columns - a strip under the dots with one bar per
// column, the focused column lit and sized by its share of the width.
//
// Three states, three looks (the distinction is WmState's, not niri's):
//   dot        belongs to this output
//   pill       the workspace this output is showing
//   lit pill   that workspace also holds input focus
// The count is dynamic: niri keeps an empty workspace at the end and drops
// spare ones, so the row grows and shrinks and nothing here assumes a length.
// State and actions both come from WmState, so nothing here knows the
// compositor.
Item {
    id: root
    width: 44
    implicitHeight: wsColumn.implicitHeight + (colStrip.visible ? colStrip.implicitHeight + 6 : 0)
    property var barScreen

    readonly property string output: root.barScreen ? root.barScreen.name
        : (WmState.focusedOutput || (WmState.workspaces[0] ? WmState.workspaces[0].output : ""))
    readonly property var workspaces: {
        const ws = WmState.workspacesFor(root.output).slice()
        ws.sort((a, b) => a.idx - b.idx)
        return ws
    }
    // the one this output shows, and whether this output is the focused one
    readonly property int shownIndex: {
        for (let i = 0; i < root.workspaces.length; i++)
            if (root.workspaces[i].visible) return i
        return -1
    }
    readonly property var shownWs: root.shownIndex >= 0 ? root.workspaces[root.shownIndex] : null
    readonly property bool hasFocus: !!(root.shownWs && root.shownWs.focused)
    // columns of the workspace this output shows
    readonly property var columns: root.shownWs ? (root.shownWs.columns || []) : []
    readonly property bool scrolling: root.shownWs
        ? (root.shownWs.scroll !== undefined ? root.shownWs.scroll
                                             : WmState.layoutMode === "scroll")
        : false

    // Static background dots
    Column {
        id: wsColumn
        anchors { top: parent.top; horizontalCenter: parent.horizontalCenter }
        spacing: 2

        Repeater {
            model: root.workspaces
            delegate: Item {
                id: dot
                required property var modelData
                width: 44; height: 14
                Rectangle {
                    width: 8; height: 8; radius: 4
                    anchors.centerIn: parent
                    color: Colors.muted
                    opacity: 0.45
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: WmState.focusWorkspace(dot.modelData)
                }
                WheelHandler {
                    onWheel: e => WmState.cycleWorkspace(e.angleDelta.y <= 0)
                }
            }
        }
    }

    // Sliding pill - glides vertically to the workspace this output shows
    Rectangle {
        id: activePill
        visible: root.shownIndex >= 0
        // slot = item height (14) + spacing (2) = 16; pill (h8) centering offset = 3
        y: root.shownIndex >= 0 ? root.shownIndex * 16 + 3 : 0
        x: (44 - 28) / 2
        width: 28; height: 8; radius: 4
        // red only on the output with focus; elsewhere a grey pill like the
        // dots, so no focus mark is left on the other monitor
        color: root.hasFocus ? Colors.color4 : Colors.muted
        opacity: root.hasFocus ? 1 : 0.45
        Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 180 } }
        Behavior on opacity { NumberAnimation { duration: 180 } }

        // Soft glow halo behind the pill
        Rectangle {
            anchors.centerIn: parent
            width: 36; height: 14; radius: 7
            color: Colors.color4
            opacity: root.hasFocus ? 0.18 : 0
            z: -1
        }
    }

    // Scrolling layout: the columns of the workspace this output shows.
    // A ROW, not a column: the workspace dots stack vertically because that is
    // how niri's workspaces move, and columns scroll sideways, so the strip has
    // to run the same way you travel through it.
    Row {
        id: colStrip
        anchors { top: wsColumn.bottom; topMargin: 5; horizontalCenter: parent.horizontalCenter }
        visible: root.scrolling && root.columns.length > 1
        spacing: 2
        // Every mark is the same size on purpose. Scaling each by width_frac
        // made the strip twitch on every window resize, and the 8px floor
        // flattened anything under ~0.31 anyway, so the widths were only honest
        // in a narrow middle band. Which column has focus is the signal; how
        // wide it happens to be is not.
        readonly property int marks: root.columns.length
        // Shrink to fit the 44px widget rather than overflow it: at 2px spacing
        // five marks still fit, past that they thin out to a minimum of 3.
        readonly property int markWidth: Math.max(3,
            Math.min(8, Math.floor((38 - (colStrip.marks - 1) * 2) / Math.max(1, colStrip.marks))))
        Repeater {
            model: colStrip.visible ? root.columns : []
            delegate: Rectangle {
                id: colBar
                required property var modelData
                width: colStrip.markWidth
                height: 3
                radius: 1.5
                readonly property bool lit: colBar.modelData.focused && root.hasFocus
                color: colBar.lit ? Colors.color4 : Colors.muted
                opacity: colBar.lit ? 1 : 0.4
                Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            }
        }
    }
}
