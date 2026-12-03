// Icon-only button (design rule 20): no visible label. The name is the tooltip
// (after 500 ms) and the accessible name for screen readers.
import QtQuick
import QtQuick.Controls
import "."

AbstractButton {
    id: root
    required property string iconName      // file name in icons/, without .svg
    required property string label          // shown as tooltip + accessible name, translatable
    property bool primary: false            // rule 16: one primary action per module

    implicitWidth: Theme.space * 5
    implicitHeight: Theme.space * 5
    Accessible.name: label
    Accessible.role: Accessible.Button
    hoverEnabled: true

    background: Rectangle {
        radius: height / 2
        color: root.primary ? Theme.accent
             : root.down ? Theme.line
             : root.hovered ? Theme.surfaceRaised : "transparent"
        Behavior on color { enabled: !Settings.eco; ColorAnimation { duration: Theme.duration } }
    }
    contentItem: Image {
        source: Qt.resolvedUrl("../icons/" + root.iconName + ".svg")
        sourceSize: Qt.size(20, 20)
        fillMode: Image.PreserveAspectFit
        horizontalAlignment: Image.AlignHCenter
        verticalAlignment: Image.AlignVCenter
        opacity: root.enabled ? 1 : 0.4
    }

    ToolTip.visible: hovered || pressed && pressAndHoldInterval > 0
    ToolTip.delay: 500
    ToolTip.text: label
}
