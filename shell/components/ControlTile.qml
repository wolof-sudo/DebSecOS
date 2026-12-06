// Control center toggle tile (design "Kontrollzentrum"): 56 high, radius 16, icon only (rule 20).
// On = light tile with dark ink, off = raised surface. Name as tooltip and accessible name.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "."

AbstractButton {
    id: root
    required property string iconName
    required property string label
    Layout.fillWidth: true
    implicitHeight: Theme.sizeRich
    hoverEnabled: true
    Accessible.role: Accessible.CheckBox
    Accessible.name: label
    Accessible.checkable: true
    Accessible.checked: checked
    background: Rectangle {
        radius: Theme.radiusRow
        color: root.checked ? Theme.text : root.hovered ? Theme.line : Theme.surfaceRaised
        Behavior on color { enabled: !Settings.eco && !Settings.reduceMotion; ColorAnimation { duration: Theme.durationShort } }
    }
    contentItem: Image {
        source: Qt.resolvedUrl("../icons/16/" + (root.checked ? "on/" : "") + root.iconName + ".svg")
        sourceSize: Qt.size(16, 16)
        fillMode: Image.PreserveAspectFit
        horizontalAlignment: Image.AlignHCenter
        verticalAlignment: Image.AlignVCenter
    }
    Tip { shown: root.hovered || root.visualFocus; immediate: root.visualFocus; text: root.label }
}
