// Tooltip (Bausteine): 32 high capsule, 16 inside, opaque #2E2E2B, text 12. Never the only
// place for information (touch has no hover). Delay comes from TooltipChain.
//   Tip { shown: parent.hovered; text: qsTr("…") }
import QtQuick
import QtQuick.Controls
import "."

ToolTip {
    id: tip
    property bool shown: false
    property bool immediate: false        // keyboard focus or an error: no waiting
    visible: shown && text !== ""
    delay: immediate ? 0 : TooltipChain.delay
    onShownChanged: if (!immediate) TooltipChain.hover(shown)
    padding: 0
    implicitHeight: Theme.sizeCompact
    implicitWidth: label.implicitWidth + Theme.space * 4
    background: Rectangle { radius: height / 2; color: Theme.tooltip }
    contentItem: Text {
        id: label
        text: tip.text
        color: Theme.textOnTooltip
        font.family: Theme.fontUi
        font.pixelSize: Theme.sizeSmall
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
    enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Settings.eco || Settings.reduceMotion ? 0 : 100; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easing } }
    exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: Settings.eco || Settings.reduceMotion ? 0 : 75; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easingExit } }
}
