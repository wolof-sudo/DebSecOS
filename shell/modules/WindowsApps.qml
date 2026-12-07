// Settings page "Windows apps": one row per Windows program (each has its own Bottles bottle).
// Per app: network on/off, shared folders, reset, delete. Backend: debsecos-winapps.
// Opened via IPC (`quickshell ipc -p /usr/share/debsecos/shell call winapps open`), which the
// "Windows apps" launcher entry does. It moves into the Settings app once that exists.
import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../components"

// The page is created when opened and dropped when closed (LazyLoader): it is rarely open, and
// a hidden window still costs memory (scripts/shell-ram.sh). State and running jobs live outside.
Scope {
    id: root
    property var apps: []
    property string confirm: ""          // "reset:<name>" or "delete:<name>" waiting for a second click
    property string shareFor: ""

    IpcHandler {
        target: "winapps"
        function open(): void { loader.active = true; }
    }

    function reload() { lister.running = true; }
    function run(args) {
        actor.command = ["debsecos-winapps"].concat(args);
        actor.running = true;
    }

    Process {
        id: lister
        command: ["debsecos-winapps", "list", "--json"]
        stdout: StdioCollector { onStreamFinished: root.apps = JSON.parse(text || "[]") }
    }
    Process { id: actor; onExited: root.reload() }

    LazyLoader {
        id: loader

        PanelWindow {
            id: page
            visible: true
            readonly property alias apps: root.apps
            property alias confirm: root.confirm
            property alias shareFor: root.shareFor
            function reload() { root.reload(); }
            function run(args) { root.run(args); }
            // dropping the window from inside one of its own handlers: wait until the handler returned
            function close() { root.confirm = ""; Qt.callLater(() => loader.active = false); }

            Component.onCompleted: { Settings.openPopups += 1; root.reload(); }
            Component.onDestruction: Settings.openPopups -= 1
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "debsecos-winapps"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            FolderDialog {
                id: folderDialog
                title: qsTr("Share a folder")
                onAccepted: page.run(["share", page.shareFor, "add", decodeURIComponent(selectedFolder.toString().replace("file://", ""))])
            }

            MouseArea { anchors.fill: parent; onClicked: page.close() }

            Rectangle {
                width: 560
                height: Math.min(parent.height * 0.8, body.implicitHeight + Theme.space * 6)
                anchors.centerIn: parent
                radius: Theme.radiusCard
                color: "transparent"
                LiquidGlass { anchors.fill: parent; radius: Theme.radiusCard; forceOverlay: true }   // Linse, overlay over windows
                MouseArea { anchors.fill: parent }

                // Rule 24: card 24 → app tiles 16 (8 px inset); buttons inside tiles sit 16 px in → free capsules
                Flickable {
                    anchors { fill: parent; margins: Theme.space }
                    contentHeight: body.implicitHeight
                    clip: true

                    ColumnLayout {
                        id: body
                        width: parent.width
                        spacing: Theme.space * 2
                        focus: page.visible
                        Keys.onEscapePressed: page.close()

                        Text {
                            Layout.margins: Theme.space * 2
                            Layout.bottomMargin: 0
                            text: qsTr("Windows apps")
                            color: Theme.text; font.family: Theme.fontUi; font.pixelSize: Theme.sizeTitle; font.letterSpacing: Theme.trackingTitle
                        }
                        Text {
                            visible: page.apps.length === 0
                            Layout.fillWidth: true
                            Layout.leftMargin: Theme.space * 2
                            Layout.rightMargin: Theme.space * 2
                            wrapMode: Text.Wrap
                            text: qsTr("Open a Windows program (.exe) and it shows up here.")
                            color: Theme.textMuted; font.family: Theme.fontUi; font.pixelSize: Theme.sizeBody
                        }

                        Repeater {
                            model: page.apps
                            delegate: Rectangle {
                              id: appRow
                              required property var modelData
                              Layout.fillWidth: true
                              implicitHeight: appCol.implicitHeight + Theme.space * 4
                              radius: Theme.radiusRow
                              color: Theme.surfaceRaised
                              ColumnLayout {
                                id: appCol
                                anchors { fill: parent; margins: Theme.space * 2 }
                                spacing: Theme.space
                                readonly property var modelData: appRow.modelData
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.title
                                        elide: Text.ElideRight
                                        color: Theme.text; font.family: Theme.fontUi; font.pixelSize: Theme.sizeBody
                                    }
                                    Text { text: qsTr("Internet"); color: Theme.textMuted; font.family: Theme.fontUi; font.pixelSize: Theme.sizeSmall }
                                    Toggle {
                                        checked: modelData.network
                                        Accessible.name: qsTr("Internet for %1").arg(modelData.title)
                                        onToggled: page.run(["set", modelData.name, "network", checked ? "on" : "off"])
                                    }
                                }
                                Repeater {
                                    model: modelData.shares
                                    delegate: RowLayout {
                                        required property string modelData
                                        Layout.fillWidth: true
                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.replace(Quickshell.env("HOME"), "~")
                                            elide: Text.ElideMiddle
                                            color: Theme.textMuted; font.family: Theme.fontUi; font.pixelSize: Theme.sizeSmall
                                        }
                                        IconButton {
                                            inRow: true
                                            iconName: "stop"
                                            label: qsTr("Stop sharing this folder")
                                            onClicked: page.run(["share", appRow.modelData.name, "remove", modelData])
                                        }
                                    }
                                }
                                RowLayout {
                                    spacing: Theme.space
                                    TextButton {
                                        text: qsTr("Share a folder")
                                        onClicked: { page.shareFor = modelData.name; folderDialog.open(); }
                                    }
                                    Item { Layout.fillWidth: true }
                                    // Irreversible actions keep text and need a second click
                                    TextButton {
                                        text: page.confirm === "reset:" + modelData.name ? qsTr("Really reset?") : qsTr("Reset")
                                        onClicked: {
                                            if (page.confirm === "reset:" + modelData.name) { page.confirm = ""; page.run(["reset", modelData.name]); }
                                            else page.confirm = "reset:" + modelData.name;
                                        }
                                    }
                                    TextButton {
                                        danger: true
                                        text: page.confirm === "delete:" + modelData.name ? qsTr("Really delete?") : qsTr("Delete")
                                        onClicked: {
                                            if (page.confirm === "delete:" + modelData.name) { page.confirm = ""; page.run(["delete", modelData.name]); }
                                            else page.confirm = "delete:" + modelData.name;
                                        }
                                    }
                                }
                            }
                        }
                        }
                    }
                }
            }
        }
    }
}
