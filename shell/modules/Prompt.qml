// Prompt: the one short system question (e.g. "Open Notepad++?") and a quiet busy pill.
// Called by helpers via IPC:  quickshell ipc -p /usr/share/debsecos/shell call prompt ask '<json>'
//   json = { title, body, actions: [{id, label, primary}], reply: <fifo path> }
// The chosen action id is written to the reply FIFO. Escape or a click outside = "cancel".
// Text buttons on purpose: a decision that runs foreign code keeps words (design proposal
// "irreversible actions keep text"); rule 20 covers icon buttons in the shell chrome.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../components"

Scope {
    id: root
    property var spec: null
    property string busyText: ""

    function answer(id) {
        if (!spec) return;
        replyProc.command = ["sh", "-c", 'printf "%s\\n" "$1" > "$2"', "sh", id, spec.reply];
        replyProc.running = true;
        spec = null;
    }

    Process { id: replyProc }

    IpcHandler {
        target: "prompt"
        function ask(json: string): void {
            if (root.spec) root.answer("cancel");      // one question at a time
            root.spec = JSON.parse(json);
        }
        function busy(text: string): void { root.busyText = text; }
        function idle(): void { root.busyText = ""; }
    }

    PanelWindow {
        id: dialog
        visible: root.spec !== null
        onVisibleChanged: Settings.openPopups += visible ? 1 : -1
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "debsecos-prompt"
        WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        MouseArea { anchors.fill: parent; onClicked: root.answer("cancel") }

        Rectangle {
            width: 400
            height: col.implicitHeight + Theme.space * 6
            anchors.centerIn: parent
            radius: Theme.radiusCard
            color: Theme.surface
            border.color: Theme.line
            Accessible.role: Accessible.Dialog
            Accessible.name: root.spec ? root.spec.title : ""
            MouseArea { anchors.fill: parent }          // clicks inside don't cancel

            ColumnLayout {
                id: col
                anchors { fill: parent; margins: Theme.space * 3 }
                spacing: Theme.space * 2
                focus: dialog.visible
                Keys.onEscapePressed: root.answer("cancel")
                Keys.onReturnPressed: {
                    const p = root.spec ? root.spec.actions.find(a => a.primary) : null;
                    if (p) root.answer(p.id);
                }

                Text {
                    Layout.fillWidth: true
                    text: root.spec ? root.spec.title : ""
                    color: Theme.text; font.family: Theme.fontUi; font.pixelSize: Theme.sizeTitle
                    wrapMode: Text.Wrap
                }
                Text {
                    Layout.fillWidth: true
                    text: root.spec ? root.spec.body : ""
                    color: Theme.textMuted; font.family: Theme.fontUi; font.pixelSize: Theme.sizeBody
                    wrapMode: Text.Wrap
                    visible: text !== ""
                }
                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    spacing: Theme.space
                    Repeater {
                        model: root.spec ? root.spec.actions.slice().reverse() : []
                        delegate: Rectangle {
                            required property var modelData
                            implicitWidth: label.implicitWidth + Theme.space * 4
                            implicitHeight: Theme.space * 5
                            radius: height / 2
                            color: modelData.primary ? Theme.accent : area.containsMouse ? Theme.surfaceRaised : "transparent"
                            Accessible.role: Accessible.Button
                            Accessible.name: modelData.label
                            Text {
                                id: label
                                anchors.centerIn: parent
                                text: modelData.label
                                color: modelData.primary ? Theme.onAccent : Theme.text
                                font.family: Theme.fontUi; font.pixelSize: Theme.sizeBody
                            }
                            MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: root.answer(modelData.id) }
                        }
                    }
                }
            }
        }
    }

    // Busy pill: small, bottom centre above the dock, no buttons. Shown while a program is prepared.
    PanelWindow {
        visible: root.busyText !== "" && root.spec === null
        anchors { bottom: true }
        margins.bottom: Theme.dockReserved + Theme.space
        implicitWidth: pill.width
        implicitHeight: pill.height
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "debsecos-busy"
        mask: Region {}
        Rectangle {
            id: pill
            width: busyLabel.implicitWidth + Theme.space * 4
            height: Theme.space * 4
            radius: height / 2
            color: Theme.surface
            border.color: Theme.line
            Text {
                id: busyLabel
                anchors.centerIn: parent
                text: root.busyText
                color: Theme.text; font.family: Theme.fontUi; font.pixelSize: Theme.sizeSmall
                Accessible.role: Accessible.StatusBar
                Accessible.name: text
            }
        }
    }
}
