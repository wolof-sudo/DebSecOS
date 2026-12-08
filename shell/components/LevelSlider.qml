// Level row (design "Kontrollzentrum"): icon, 8 px track, value in percent (12 px, Text 2).
// Drag or click on the track; arrow keys move 5 %. Emits moved(value 0..1) on user changes only.
import QtQuick
import QtQuick.Layouts
import "."

Item {
    id: root
    required property string iconName
    required property string label
    property real value: 0
    signal moved(real value)
    implicitHeight: Theme.space * 3
    activeFocusOnTab: true
    Accessible.role: Accessible.Slider
    Accessible.name: label
    Keys.onLeftPressed: root.moved(Math.max(0, value - 0.05))
    Keys.onRightPressed: root.moved(Math.min(1, value + 0.05))

    RowLayout {
        anchors.fill: parent
        spacing: Theme.space * 2
        Image { source: Qt.resolvedUrl("../icons/16/" + root.iconName + ".svg"); sourceSize: Qt.size(16, 16) }
        Item {
            id: track
            Layout.fillWidth: true
            Layout.fillHeight: true
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width; height: Theme.space
                radius: height / 2
                color: Theme.line
                border { width: root.activeFocus ? 1 : 0; color: Theme.accent }
                Rectangle {
                    width: Math.max(height, parent.width * Math.min(1, root.value)); height: parent.height
                    radius: height / 2
                    color: Theme.text
                }
            }
            MouseArea {
                anchors.fill: parent
                function at(x) { return Math.max(0, Math.min(1, x / width)); }
                onPressed: mouse => { root.forceActiveFocus(); root.moved(at(mouse.x)); }
                onPositionChanged: mouse => { if (pressed) root.moved(at(mouse.x)); }
            }
        }
        Text {
            Layout.preferredWidth: Theme.space * 5
            horizontalAlignment: Text.AlignRight
            text: qsTr("%1 %").arg(Math.round(root.value * 100))
            font.family: Theme.fontUi; font.pixelSize: Theme.sizeSmall; font.features: { "tnum": 1 }
            color: Theme.text          // rule 26: no grey text on overlay glass (control center)
        }
    }
}
