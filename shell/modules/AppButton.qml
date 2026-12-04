// One app in the taskbar: 40×40 hit area, 32 px round button, 20 px icon, state ring.
// Icon only (rule 20): the name is the tooltip and the accessible name.
import QtQuick
import QtQuick.Controls
import Quickshell
import "../components"

AbstractButton {
    id: btn
    required property var group
    required property var taskModel     // TaskbarModel
    required property int position      // 1-based, for the screen reader ("2 of 5")
    required property int total
    signal showWindows()
    signal showMenu()

    readonly property int windowCount: group.windows.length
    implicitWidth: Theme.taskbarSlot
    implicitHeight: Theme.taskbarSlot
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus

    readonly property string appName: group.entry ? group.entry.name : group.id
    Accessible.role: Accessible.Button
    Accessible.name: windowCount > 1 ? qsTr("%1, %2 windows").arg(appName).arg(windowCount) : appName
    Accessible.description: qsTr("%1 of %2").arg(position).arg(total)

    onClicked: windowCount > 1 ? btn.showWindows() : btn.taskModel.activate(group)
    Keys.onReturnPressed: event => {
        if (event.modifiers & Qt.ShiftModifier) btn.taskModel.newWindow(group); else btn.clicked();
    }
    Keys.onPressed: event => {
        if (event.key === Qt.Key_F10 && (event.modifiers & Qt.ShiftModifier)) { btn.showMenu(); event.accepted = true; }
    }
    TapHandler { acceptedButtons: Qt.RightButton; onTapped: btn.showMenu() }
    TapHandler { acceptedButtons: Qt.MiddleButton; onTapped: btn.taskModel.newWindow(group) }

    // press feedback: scale .94, 150 ms. Optional magnification (D15): only the hovered icon
    // grows to 125 % from its bottom edge; scale does not touch the layout, so neighbours stay still.
    transformOrigin: Item.Bottom
    scale: down ? Theme.taskbarPressScale : (hovered && Settings.magnifyActive ? Theme.dockMagnifyScale : 1)
    Behavior on scale {
        enabled: !Settings.eco && !Settings.reduceMotion
        NumberAnimation { duration: btn.down ? Theme.taskbarDurPress : Theme.dockMagnifyMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easing }
    }

    background: Item {
        Rectangle {
            anchors.centerIn: parent
            width: Theme.taskbarButton
            height: Theme.taskbarButton
            radius: width / 2
            color: btn.group.active ? Theme.text : btn.hovered ? Theme.surfaceRaised : "transparent"
        }
        StateRing {
            anchors.fill: parent
            windows: btn.windowCount
            active: btn.group.active
            urgent: btn.group.urgent
            launching: btn.group.launching
        }
        // keyboard focus: 2 px Text1, 4 px away from the ring
        Rectangle {
            anchors.centerIn: parent
            visible: btn.visualFocus
            width: Theme.taskbarSlot + Theme.taskbarFocusGap
            height: width
            radius: width / 2
            color: "transparent"
            border.width: Theme.taskbarFocusWidth
            border.color: Theme.text
        }
    }

    contentItem: Item {
        Image {
            anchors.centerIn: parent
            source: Quickshell.iconPath(btn.group.entry ? btn.group.entry.icon : btn.group.id, "application-x-executable")
            sourceSize: Qt.size(Theme.taskbarIcon, Theme.taskbarIcon)
            width: Theme.taskbarIcon
            height: Theme.taskbarIcon
            opacity: btn.group.launching ? 0.5 : 1
        }
    }

    ToolTip.visible: hovered || visualFocus || group.failed
    ToolTip.delay: visualFocus || group.failed ? 0 : Theme.taskbarTooltipDelayMs
    ToolTip.timeout: group.failed ? 3000 : -1
    ToolTip.text: group.failed ? qsTr("Could not start") : appName
}
