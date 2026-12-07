// Prompt: the one short system question (e.g. "Open Notepad++?") and a quiet busy pill.
// Called by helpers via IPC:  quickshell ipc -p /usr/share/debsecos/shell call prompt ask '<json>'
//   json = { title, body, actions: [{id, label, primary}], reply: <fifo path> }
//   busy "<text>" / idle            quiet pill while something works (after 300 ms, min 500 ms)
//   toast '<json>'                  undo toast: { text, undo: [argv], commit: [argv] } – 6 s, then
//                                   commit runs; "Undo" runs undo instead (Bausteine: undo, not "are you sure")
// The chosen action id is written to the reply FIFO. Escape or a click outside = "cancel".
// Text buttons on purpose: a decision that runs foreign code keeps words (design proposal
// "irreversible actions keep text"); rule 20 covers icon buttons in the shell chrome.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../components"

Scope {
    id: root
    property var spec: null
    property string busyText: ""
    property var toastSpec: null
    DelayedBusy { id: busyGate; busy: root.busyText !== "" }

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
        function toast(json: string): void {
            if (root.toastSpec) root.finishToast(false);      // one toast at a time: commit the old one
            root.toastSpec = JSON.parse(json);
            toastTimer.restart();
        }
    }

    function finishToast(undo) {
        const t = toastSpec;
        if (!t) return;
        toastSpec = null;
        toastTimer.stop();
        const cmd = undo ? t.undo : t.commit;
        if (cmd && cmd.length) Quickshell.execDetached(cmd);
    }
    Timer { id: toastTimer; interval: Theme.behaviorUndoMs; onTriggered: root.finishToast(false) }

    // Both windows exist only while they show (LazyLoader): a hidden window still costs memory
    // (scripts/shell-ram.sh), and these are rare.
    LazyLoader {
        active: root.spec !== null
        PanelWindow {
            id: dialog
            visible: true
            Component.onCompleted: Settings.openPopups += 1
            Component.onDestruction: Settings.openPopups -= 1
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "debsecos-prompt"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            MouseArea { anchors.fill: parent; onClicked: root.answer("cancel") }

            Rectangle {
                width: 400
                height: col.implicitHeight + Theme.space * 6
                anchors.centerIn: parent
                radius: Theme.radiusCard
                color: "transparent"
                LiquidGlass { anchors.fill: parent; radius: Theme.radiusCard; forceOverlay: true }   // Linse, overlay over windows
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
                        color: Theme.text; font.family: Theme.fontUi; font.pixelSize: Theme.sizeTitle; font.letterSpacing: Theme.trackingTitle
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
                            delegate: TextButton {
                                required property var modelData
                                text: modelData.label
                                primary: modelData.primary === true
                                onClicked: root.answer(modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }

    // Busy pill and undo toast: bottom centre above the dock, opaque (glass budget, rule 22),
    // tooltip material. Busy shows only after 300 ms and stays at least 500 ms (DelayedBusy).
    LazyLoader {
        active: (busyGate.showing || root.toastSpec !== null) && root.spec === null
        PanelWindow {
            visible: true
            anchors { bottom: true }
            margins.bottom: Theme.dockReserved + Theme.space
            implicitWidth: pill.width
            implicitHeight: pill.height
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "debsecos-busy"
            mask: Region { item: root.toastSpec ? pill : null }
            Rectangle {
                id: pill
                readonly property bool isToast: root.toastSpec !== null
                width: pillRow.implicitWidth + (isToast ? Theme.space * 3 : Theme.space * 4)
                height: isToast ? Theme.sizeLarge : Theme.sizeCompact
                radius: height / 2
                color: Theme.tooltip
                Row {
                    id: pillRow
                    anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: Theme.space * 2 }
                    spacing: Theme.space
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: pill.isToast ? root.toastSpec.text : root.busyText
                        color: Theme.textOnTooltip; font.family: Theme.fontUi
                        font.pixelSize: pill.isToast ? Theme.sizeBody : Theme.sizeSmall
                        Accessible.role: Accessible.StatusBar
                        Accessible.name: text
                    }
                    AbstractButton {
                        visible: pill.isToast && (root.toastSpec.undo || []).length > 0
                        anchors.verticalCenter: parent.verticalCenter
                        implicitHeight: Theme.sizeCompact
                        implicitWidth: undoLabel.implicitWidth + Theme.space * 3
                        Accessible.role: Accessible.Button
                        Accessible.name: undoLabel.text
                        onClicked: root.finishToast(true)
                        background: Rectangle { radius: height / 2; color: parent.hovered ? Qt.rgba(1, 1, 1, 0.12) : "transparent" }
                        contentItem: Text {
                            id: undoLabel
                            text: qsTr("Undo")
                            font.weight: Font.DemiBold
                            color: Theme.textOnTooltip; font.family: Theme.fontUi; font.pixelSize: Theme.sizeBody
                            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                        }
                    }
                }
            }
        }
    }
}
