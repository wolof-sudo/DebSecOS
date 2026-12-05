// Dock reveal edge: its own thin layer surface along the bottom of the screen.
// The reveal zone used to be a 2 px input mask on the dock window itself; in the demo VM the
// pointer at the bottom edge never reached it (no hover event at all). A separate surface whose
// whole area takes input does not depend on mask regions. It stays while the dock is out, so a
// pointer resting on the edge keeps the dock out instead of hiding and re-revealing it.
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"

PanelWindow {
    id: edge
    required property var dock

    screen: dock.screen
    visible: dock.visible && Settings.autohide
    anchors { bottom: true; left: true; right: true }
    implicitHeight: Math.max(1, Theme.dockRevealZone)
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "debsecos-dock-edge"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        onContainsMouseChanged: edge.dock.edgeHover(containsMouse)
    }
}
