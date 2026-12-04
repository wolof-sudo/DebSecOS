// Icon-only button (design rule 20): no visible label. The name is the tooltip
// (after 500 ms) and the accessible name for screen readers.
import QtQuick
import QtQuick.Controls
import "."

AbstractButton {
    id: root
    required property string iconName      // file name in icons/, without .svg
    required property string label          // shown as tooltip + accessible name, translatable
    property bool primary: false            // rule 16: one primary action per module; 48 accent circle
    // Visible circle: 40 standard, 24 inline (bar), 48 primary. Click area never below 40.
    property int size: primary ? Theme.sizeLarge : inRow ? Theme.sizeCompact : Theme.sizeStandard
    property bool inRow: false              // button inside a 16-radius row: 32, radius 8 (rule 24)
    property bool danger: false             // live state that needs attention (e.g. screen shared)

    implicitWidth: Math.max(size, Theme.behaviorHitMin)
    implicitHeight: Math.max(size, Theme.behaviorHitMin)
    Accessible.name: label
    Accessible.role: Accessible.Button
    hoverEnabled: true

    background: Item { Rectangle {
        anchors.centerIn: parent
        width: root.size; height: root.size
        radius: root.inRow ? Theme.radiusInner : height / 2
        color: root.danger ? Theme.danger : root.primary ? Theme.accent
             : root.down ? Theme.line
             : root.hovered ? Theme.surfaceRaised : "transparent"
        Behavior on color { enabled: !Settings.eco; ColorAnimation { duration: 100 } }
    } }
    contentItem: Image {
        source: Qt.resolvedUrl("../icons/16/" + root.iconName + ".svg")
        sourceSize: Qt.size(16, 16)
        fillMode: Image.PreserveAspectFit
        horizontalAlignment: Image.AlignHCenter
        verticalAlignment: Image.AlignVCenter
        opacity: root.enabled ? 1 : 0.4
    }

    Tip { shown: root.hovered || root.visualFocus; immediate: root.visualFocus; text: root.label }
}
