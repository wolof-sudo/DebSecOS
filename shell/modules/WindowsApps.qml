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

PanelWindow {
    id: page
    visible: false
    property var apps: []
    property string confirm: ""          // "reset:<name>" or "delete:<name>" waiting for a second click
    property string shareFor: ""

    onVisibleChanged: { Settings.openPopups += visible ? 1 : -1; if (visible) reload(); }
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "debsecos-winapps"
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    IpcHandler {
        target: "winapps"
        function open(): void { page.visible = true; }
    }

    function reload() { lister.running = true; }
    function run(args) {
        actor.command = ["debsecos-winapps"].concat(args);
        actor.running = true;
    }

    Process {
        id: lister
        command: ["debsecos-winapps", "list", "--json"]
        stdout: StdioCollector { onStreamFinished: page.apps = JSON.parse(text || "[]") }
    }
    Process { id: actor; onExited: page.reload() }

    FolderDialog {
        id: folderDialog
        title: qsTr("Share a folder")
        onAccepted: page.run(["share", page.shareFor, "add", decodeURIComponent(selectedFolder.toString().replace("file://", ""))])
    }

    MouseArea { anchors.fill: parent; onClicked: page.visible = false }

    Rectangle {
        width: 560
        height: Math.min(parent.height * 0.8, body.implicitHeight + Theme.space * 6)
        anchors.centerIn: parent
        radius: Theme.radiusCard
        color: Theme.surface
        border.color: Theme.line
        MouseArea { anchors.fill: parent }

        Flickable {
            anchors { fill: parent; margins: Theme.space * 3 }
            contentHeight: body.implicitHeight
            clip: true

            ColumnLayout {
                id: body
                width: parent.width
                spacing: Theme.space * 2
                focus: page.visible
                Keys.onEscapePressed: page.visible = false

                Text {
                    text: qsTr("Windows apps")
                    color: Theme.text; font.family: Theme.fontUi; font.pixelSize: Theme.sizeTitle
                }
                Text {
                    visible: page.apps.length === 0
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: qsTr("Open a Windows program (.exe) and it shows up here.")
                    color: Theme.textMuted; font.family: Theme.fontUi; font.pixelSize: Theme.sizeBody
                }

                Repeater {
                    model: page.apps
                    delegate: ColumnLayout {
                        id: appRow
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: Theme.space

                        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.line }
                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                Layout.fillWidth: true
                                text: modelData.title
                                elide: Text.ElideRight
                                color: Theme.text; font.family: Theme.fontUi; font.pixelSize: Theme.sizeBody
                            }
                            Text { text: qsTr("Internet"); color: Theme.textMuted; font.family: Theme.fontUi; font.pixelSize: Theme.sizeSmall }
                            Switch {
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
                                    iconName: "stop"
                                    label: qsTr("Stop sharing this folder")
                                    onClicked: page.run(["share", appRow.modelData.name, "remove", modelData])
                                }
                            }
                        }
                        RowLayout {
                            spacing: Theme.space
                            Button {
                                text: qsTr("Share a folder")
                                onClicked: { page.shareFor = modelData.name; folderDialog.open(); }
                            }
                            Item { Layout.fillWidth: true }
                            // Irreversible actions keep text and need a second click
                            Button {
                                text: page.confirm === "reset:" + modelData.name ? qsTr("Really reset?") : qsTr("Reset")
                                onClicked: {
                                    if (page.confirm === "reset:" + modelData.name) { page.confirm = ""; page.run(["reset", modelData.name]); }
                                    else page.confirm = "reset:" + modelData.name;
                                }
                            }
                            Button {
                                text: page.confirm === "delete:" + modelData.name ? qsTr("Really delete?") : qsTr("Delete")
                                palette.buttonText: Theme.danger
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
