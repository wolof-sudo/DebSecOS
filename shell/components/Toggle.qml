// Switch (Bausteine): 40 × 24 capsule, knob 16, 4 px gap. Click area 40 × 40.
import QtQuick
import QtQuick.Controls
import "."

AbstractButton {
    id: root
    checkable: true
    implicitWidth: Theme.sizeStandard
    implicitHeight: Theme.behaviorHitMin
    hoverEnabled: true
    Accessible.role: Accessible.CheckBox
    Accessible.checkable: true
    Accessible.checked: checked
    background: Item {}
    contentItem: Item {
        Rectangle {
            id: track
            anchors.centerIn: parent
            width: Theme.sizeStandard; height: Theme.sizeInline
            radius: height / 2
            color: root.checked ? Theme.accent : Theme.line
            Behavior on color { enabled: !Settings.eco && !Settings.reduceMotion; ColorAnimation { duration: 150 } }
            Rectangle {
                width: 16; height: 16; radius: 8
                y: 4
                x: root.checked ? track.width - width - 4 : 4
                color: root.checked ? Theme.textOnAccent : Theme.text
                Behavior on x { enabled: !Settings.eco && !Settings.reduceMotion; NumberAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easing } }
            }
        }
        Rectangle {          // keyboard focus ring, 2 px outside the track
            anchors.centerIn: parent
            width: track.width + 8; height: track.height + 8; radius: height / 2
            color: "transparent"; border.width: 2; border.color: Theme.accent
            visible: root.visualFocus
        }
    }
}
