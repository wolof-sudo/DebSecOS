// Text button for decisions and irreversible actions (they keep words; design proposal).
// Free-standing control → capsule (rule 24). Height 40, 8-px grid.
import QtQuick
import QtQuick.Controls
import "."

AbstractButton {
    id: root
    property bool primary: false
    property bool danger: false
    implicitWidth: label.implicitWidth + Theme.space * 4
    implicitHeight: Theme.space * 5
    hoverEnabled: true
    Accessible.role: Accessible.Button
    Accessible.name: text
    background: Rectangle {
        radius: height / 2
        color: root.primary ? Theme.accent : root.down ? Theme.line : root.hovered ? Theme.surfaceRaised : "transparent"
        border.color: root.primary ? "transparent" : Theme.line
        Behavior on color { enabled: !Settings.eco; ColorAnimation { duration: Theme.duration } }
    }
    contentItem: Text {
        id: label
        text: root.text
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        color: root.primary ? Theme.textOnAccent : root.danger ? Theme.danger : Theme.text
        font.family: Theme.fontUi
        font.pixelSize: Theme.sizeBody
    }
}
