// Tooltip chain (Bausteine): the first tooltip waits 500 ms; while the pointer moves on to a
// neighbour within 300 ms, the next one opens at once. Every Tip reports hover here.
pragma Singleton
import QtQuick
import Quickshell

Singleton {
    id: root
    property bool warm: false
    property int hovering: 0
    readonly property int delay: warm ? 0 : Theme.behaviorTooltipDelayMs

    function hover(on) {
        hovering = Math.max(0, hovering + (on ? 1 : -1));
        if (on) { cool.stop(); if (!warm) warmUp.restart(); }
        else if (hovering === 0) { warmUp.stop(); if (warm) cool.restart(); }
    }
    Timer { id: warmUp; interval: Theme.behaviorTooltipDelayMs; onTriggered: root.warm = true }
    Timer { id: cool; interval: Theme.behaviorTooltipSkipMs; onTriggered: root.warm = false }
}
