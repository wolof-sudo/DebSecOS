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
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    GlobalShortcut { name: "launcher"; onPressed: launcher.visible = !launcher.visible }

    MouseArea { anchors.fill: parent; onClicked: launcher.visible = false }

    Rectangle {
        id: panel
        width: 640
        height: Math.min(480, column.implicitHeight + Theme.space * 4)
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.2
        radius: Theme.radiusCard
        color: Theme.surface
        // Glass on the launcher is allowed by rule 22 (only one popup at a time).

        ColumnLayout {
            id: column
            anchors.fill: parent
            anchors.margins: Theme.space * 2
            spacing: Theme.space

            TextInput {
                id: search
                Layout.fillWidth: true
                focus: launcher.visible
                color: Theme.text
                font.family: Theme.fontUi
                font.pixelSize: Theme.sizeTitle
                Accessible.name: qsTr("Search")
                Keys.onEscapePressed: launcher.visible = false
                Keys.onReturnPressed: if (results.count > 0) results.itemAtIndex(0).launch()
            }

            ListView {
                id: results
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: ScriptModel {
                    values: DesktopEntries.applications.values
                        .filter(a => !a.noDisplay && !Settings.hiddenApps.includes(a.id) && a.name.toLowerCase().includes(search.text.toLowerCase()))
                        .slice(0, 8)
                }
                delegate: Item {
                    required property var modelData
                    width: ListView.view.width
                    height: Theme.space * 5
                    function launch() { modelData.execute(); launcher.visible = false; search.text = "" }
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.space * 2
                        Image { source: Quickshell.iconPath(modelData.icon, true); sourceSize: Qt.size(24, 24) }
                        Text { text: modelData.name; color: Theme.text; font.family: Theme.fontUi; font.pixelSize: Theme.sizeBody }
                    }
                    MouseArea { anchors.fill: parent; onClicked: parent.launch() }
                }
            }
        }
    }
}
