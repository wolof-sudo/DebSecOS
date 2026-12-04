// Segment choice (Bausteine): 40 high capsule, options are capsules 4 px inside it
// (concentric, rule 24). Also used instead of tabs.
//   Segmented { model: [qsTr("Light"), qsTr("Dark"), qsTr("Auto")]; current: 2; onPicked: i => … }
import QtQuick
import "."

Rectangle {
    id: root
    property var model: []
    property int current: 0
    signal picked(int index)
    implicitHeight: Theme.sizeStandard
    implicitWidth: row.implicitWidth + 8
    radius: height / 2
    color: Theme.surfaceRaised
    Accessible.role: Accessible.PageTabList

    Row {
        id: row
        anchors.centerIn: parent
        Repeater {
            model: root.model
            delegate: Rectangle {
                id: opt
                required property string modelData
                required property int index
                readonly property bool active: index === root.current
                height: root.height - 8
                width: label.implicitWidth + Theme.space * 4
                radius: height / 2
                color: active ? Theme.surface : area.containsMouse ? Theme.line : "transparent"
                Behavior on color { enabled: !Settings.eco && !Settings.reduceMotion; ColorAnimation { duration: 150 } }
                Accessible.role: Accessible.PageTab
                Accessible.name: modelData
                Accessible.selected: active
                Text {
                    id: label
                    anchors.centerIn: parent
                    text: opt.modelData
                    color: opt.active ? Theme.text : Theme.textMuted
                    font.family: Theme.fontUi; font.pixelSize: Theme.sizeBody
                }
                MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: { root.current = opt.index; root.picked(opt.index); } }
            }
        }
    }
}
