// Dock: floating island at the bottom centre (owner decision 2026-12-04, replaces design 30a).
// Final sizes and the glass decision come from the design (taskbar-tokens.md); until then
// it uses the taskbar tokens and stays FLAT (rule 22: bar + capsule + one popup are glass).
import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../components"

PanelWindow {
    id: dock
    property Item wallpaper
    readonly property bool fullscreenHere: {
        const a = ToplevelManager.activeToplevel;
        return a !== null && a.fullscreen && a.screens.some(s => s.name === dock.screen.name);
    }
    property bool hidden: Settings.autohide && !hover.hovered && !windowList.visible && !menu.visible && !keyboardActive
    property bool keyboardActive: false

    visible: Settings.taskbarEnabled && !fullscreenHere
    anchors { bottom: true; left: true; right: true }
    implicitHeight: Theme.barHeight
    color: "transparent"
    exclusiveZone: Settings.autohide ? 0 : implicitHeight
    WlrLayershell.namespace: "debsecos-dock"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: keyboardActive ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    // when hidden only a thin strip at the bottom edge reacts (reveal zone)
    mask: Region { item: dock.hidden ? revealZone : island }

    TaskbarModel { id: tasks; screen: dock.screen }

    Item {
        id: revealZone
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: Theme.barRevealZone
    }
    HoverHandler { id: hover }

    GlobalShortcut {
        name: "taskbar"     // Super+T (hyprland.conf)
        onPressed: { dock.keyboardActive = true; row.children.length > 0 && pinnedRepeater.itemAt(0)?.forceActiveFocus(); }
    }

    Rectangle {
        id: island
        anchors.horizontalCenter: parent.horizontalCenter
        y: dock.hidden ? dock.height : (dock.height - height - Theme.barTopGap)
        width: row.implicitWidth + Theme.taskbarPadding * 2
        height: Theme.barIslandHeight
        radius: height / 2
        color: Theme.surface        // flat until the glass budget is decided (rule 22)
        Behavior on y { enabled: !Settings.eco; NumberAnimation { duration: Theme.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easing } }
        Behavior on width { enabled: !Settings.eco; NumberAnimation { duration: Theme.taskbarDurOpen; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easing } }

        Accessible.role: Accessible.ToolBar
        Accessible.name: qsTr("Taskbar")

        Row {
            id: row
            anchors.centerIn: parent
            LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
            LayoutMirroring.childrenInherit: true

            Row {
                Accessible.role: Accessible.Grouping
                Accessible.name: qsTr("Pinned apps")
                Repeater {
                    id: pinnedRepeater
                    model: tasks.groups.pinned
                    delegate: AppButton {
                        required property var modelData
                        required property int index
                        group: modelData; taskModel: tasks
                        position: index + 1; total: tasks.groups.all.length
                        onShowWindows: windowList.openFor(this, modelData)
                        onShowMenu: menu.openFor(this, modelData)
                        Keys.onPressed: event => {
                            if (event.modifiers & Qt.AltModifier && (event.key === Qt.Key_Left || event.key === Qt.Key_Right)) {
                                Settings.movePin(modelData.id, event.key === Qt.Key_Right ? 1 : -1);
                                event.accepted = true;
                            }
                        }
                    }
                }
            }
            Item { width: tasks.groups.others.length > 0 ? Theme.taskbarGroupGap : 0; height: 1 }
            Row {
                Accessible.role: Accessible.Grouping
                Accessible.name: qsTr("Other open apps")
                Repeater {
                    model: tasks.groups.others
                    delegate: AppButton {
                        required property var modelData
                        required property int index
                        group: modelData; taskModel: tasks
                        position: tasks.groups.pinned.length + index + 1; total: tasks.groups.all.length
                        onShowWindows: windowList.openFor(this, modelData)
                        onShowMenu: menu.openFor(this, modelData)
                    }
                }
            }
        }
        Keys.onEscapePressed: dock.keyboardActive = false
    }

    // Window list: app with several windows. Titles are text because they are content (rule 20).
    PopupWindow {
        id: windowList
        property var group: null
        anchor.window: dock
        anchor.edges: Edges.Top
        anchor.gravity: Edges.Top
        implicitWidth: Theme.taskbarListWidth
        implicitHeight: Math.min(group ? group.windows.length : 0, Theme.taskbarListMaxRows) * Theme.taskbarListRow + Theme.space * 2
        color: "transparent"
        function openFor(item, g) {
            group = g;
            anchor.item = item;
            visible = true;
        }
        Rectangle {
            anchors.fill: parent
            radius: Theme.taskbarPopupRadius
            color: Theme.surfaceRaised
            ListView {
                anchors.fill: parent
                anchors.margins: Theme.space
                clip: true
                model: windowList.group ? windowList.group.windows : []
                delegate: ItemDelegate {
                    required property var modelData
                    width: ListView.view.width
                    height: Theme.taskbarListRow
                    text: modelData.title
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.sizeBody
                    highlighted: modelData.activated
                    onClicked: { modelData.activate(); windowList.visible = false; }
                }
            }
        }
    }

    // Context menu: text allowed in menus (design proposal accepted for menus).
    PopupWindow {
        id: menu
        property var group: null
        anchor.window: dock
        anchor.edges: Edges.Top
        anchor.gravity: Edges.Top
        implicitWidth: Theme.taskbarMenuWidth
        implicitHeight: menuColumn.implicitHeight + Theme.space * 2
        color: "transparent"
        function openFor(item, g) { group = g; anchor.item = item; visible = true; }
        Rectangle {
            anchors.fill: parent
            radius: Theme.taskbarPopupRadius
            color: Theme.surfaceRaised
            Column {
                id: menuColumn
                anchors.fill: parent
                anchors.margins: Theme.space
                MenuItem {
                    width: parent.width; height: Theme.taskbarMenuRow
                    text: menu.group && menu.group.pinned ? qsTr("Unpin") : qsTr("Pin")
                    onClicked: { menu.group.pinned ? Settings.unpin(menu.group.id) : Settings.pin(menu.group.id); menu.visible = false; }
                }
                MenuItem {
                    width: parent.width; height: Theme.taskbarMenuRow
                    text: qsTr("New window")
                    onClicked: { tasks.newWindow(menu.group); menu.visible = false; }
                }
                MenuItem {
                    width: parent.width; height: Theme.taskbarMenuRow
                    visible: menu.group && menu.group.windows.length > 0
                    text: qsTr("Close all")
                    onClicked: { tasks.closeAll(menu.group); menu.visible = false; }
                }
            }
        }
    }
}
