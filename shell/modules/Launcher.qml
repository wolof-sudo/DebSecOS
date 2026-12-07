// Launcher: one search field, results as icon + name. No categories menu, no "Security" section (D4).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../components"

PanelWindow {
    id: launcher
    visible: false
    onVisibleChanged: Settings.openPopups += visible ? 1 : -1
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "debsecos-launcher"      // Hyprland blur layerrule matches this
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    GlobalShortcut { name: "launcher"; onPressed: launcher.visible = !launcher.visible }

    MouseArea { anchors.fill: parent; onClicked: launcher.visible = false }

    Rectangle {
        id: panel
        width: 640
        height: Math.min(560, search.parent.implicitHeight + results.contentHeight + Theme.space * 3)
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.2
        radius: Theme.radiusCard
        color: "transparent"
        // Glass on the launcher is allowed by rule 22: the dock turns opaque while it is open.
        LiquidGlass { anchors.fill: parent; radius: Theme.radiusCard; forceOverlay: true }   // Linse, overlay over windows

        // Rule 24: card 24 → search field and rows 16 (8 px inset) → icon tile 8 (8 px inset)
        ColumnLayout {
            id: column
            anchors.fill: parent
            anchors.margins: Theme.space
            spacing: Theme.space

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Theme.space * 7
                radius: Theme.radiusRow
                color: Theme.surfaceRaised
                TextInput {
                    id: search
                    anchors { fill: parent; leftMargin: Theme.space * 3; rightMargin: Theme.space * 3 }   // search field: inside 24
                    verticalAlignment: TextInput.AlignVCenter
                    focus: launcher.visible
                    color: Theme.text
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.sizeTitle
                    font.letterSpacing: Theme.trackingTitle
                    Accessible.name: qsTr("Search")
                    Keys.onEscapePressed: launcher.visible = false
                    Keys.onReturnPressed: if (results.count > 0) results.itemAtIndex(0).launch()
                }
            }

            ListView {
                id: results
                Layout.fillWidth: true
                Layout.fillHeight: true
                implicitHeight: contentHeight
                clip: true
                model: ScriptModel {
                    values: DesktopEntries.applications.values
                        .filter(a => !a.noDisplay && !Settings.hiddenApps.includes(a.id) && a.name.toLowerCase().includes(search.text.toLowerCase()))
                        .slice(0, 8)
                }
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    height: Theme.space * 7
                    radius: Theme.radiusRow
                    color: rowArea.containsMouse || (index === 0 && search.text !== "") ? Theme.surfaceRaised : "transparent"
                    function launch() { modelData.execute(); launcher.visible = false; search.text = "" }
                    Rectangle {
                        id: tile
                        x: Theme.space
                        anchors.verticalCenter: parent.verticalCenter
                        width: Theme.space * 5; height: width
                        radius: Theme.radiusInner
                        color: Theme.surfaceRaised
                        Image { anchors.centerIn: parent; source: Quickshell.iconPath(row.modelData.icon, true); sourceSize: Qt.size(24, 24) }
                    }
                    Text {
                        anchors { left: tile.right; leftMargin: Theme.space * 2; right: parent.right; rightMargin: Theme.space * 2; verticalCenter: parent.verticalCenter }
                        text: row.modelData.name
                        elide: Text.ElideRight
                        color: Theme.text; font.family: Theme.fontUi; font.pixelSize: Theme.sizeBody
                    }
                    MouseArea { id: rowArea; anchors.fill: parent; hoverEnabled: true; onClicked: row.launch() }
                }
            }
        }
    }
}
