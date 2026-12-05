// Dock: floating capsule at the bottom centre (owner decision 2026-12-04; design screens 37–40).
// macOS is inspiration only: own shape (capsule from the handle line), ring state signal,
// no shelf, no trash; hover magnification only as a setting (D15, default off). Autohide is on by default.
import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import "../components"

PanelWindow {
    id: dock
    property Item wallpaper

    readonly property bool fullscreenHere: {
        const a = ToplevelManager.activeToplevel;
        return a !== null && a.fullscreen && a.screens.some(s => s.name === dock.screen.name);
    }
    readonly property bool popupOpen: windowList.visible || menu.visible
    readonly property bool anyUrgent: tasks.groups.all.some(g => g.urgent)

    // shown = the dock is out; with autohide off it is always out
    property bool shown: !Settings.autohide
    property bool keyboardActive: false

    visible: Settings.taskbarEnabled && !fullscreenHere          // fullscreen/game: dock, line and zone gone
    anchors { bottom: true; left: true; right: true }
    implicitHeight: Theme.dockHeight + Theme.dockBottomGap * 2 + Theme.taskbarTooltipHeight
    color: "transparent"
    exclusiveZone: Settings.autohide ? 0 : Theme.dockReserved
    WlrLayershell.namespace: "debsecos-dock"
    WlrLayershell.layer: WlrLayer.Top
    // Super+T must take the keyboard at once (OnDemand only focuses after a click; seen in the
    // demo VM). Esc gives it back.
    WlrLayershell.keyboardFocus: keyboardActive ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    // input only where something is: the dock when out, else the handle line (the screen edge
    // itself belongs to DockEdge)
    mask: Region { item: dock.shown ? island : handleHit }

    TaskbarModel { id: tasks; screen: dock.screen }

    // For tests and helpers: quickshell ipc -p /usr/share/debsecos/shell call dock state
    IpcHandler {
        target: "dock"
        enabled: dock.screen === Quickshell.screens[0]
        function state(): string { return dock.shown ? "shown" : "hidden"; }
    }

    onPopupOpenChanged: {
        Settings.openPopups += popupOpen ? 1 : -1;
        if (!popupOpen) hideTimer.restart();
    }
    Component.onDestruction: if (popupOpen) Settings.openPopups -= 1

    // ---- autohide -------------------------------------------------------------
    // The reveal edge is its own surface (DockEdge.qml, created next to the dock in shell.qml).
    property bool edgeHovered: false
    function edgeHover(inside) {
        edgeHovered = inside;
        console.info("dock: edge", inside);
        if (inside) { hideTimer.stop(); if (!shown) dwellTimer.restart(); }
        else { if (!handleHover.hovered) dwellTimer.stop(); hideTimer.restart(); }
    }
    Timer { id: dwellTimer; interval: Theme.dockRevealDwellMs; onTriggered: dock.shown = true }
    Timer {
        id: hideTimer
        interval: Theme.dockHideDelayMs
        onTriggered: if (Settings.autohide && !islandHover.hovered && !dock.edgeHovered && !dock.popupOpen && !dock.keyboardActive) dock.shown = false
    }

    GlobalShortcut {
        name: "taskbar"     // Super+T: show the dock and focus the active app
        onPressed: {
            dock.shown = true;
            dock.keyboardActive = true;
            const all = tasks.groups.all;
            const i = Math.max(0, all.findIndex(g => g.active));
            buttonAt(i)?.forceActiveFocus();
        }
    }
    function buttonAt(i) {
        const p = tasks.groups.pinned.length;
        return i < p ? pinnedRepeater.itemAt(i) : otherRepeater.itemAt(i - p);
    }

    // Hover target around the handle line while the dock is hidden (above the edge surface).
    Item {
        id: handleHit
        width: Theme.dockHandleWidth + Theme.space * 2
        height: Theme.dockHandleGap + Theme.dockHandleHeight + Theme.space - Theme.dockRevealZone
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Theme.dockRevealZone }
        HoverHandler {
            id: handleHover
            onHoveredChanged: {
                if (hovered) { hideTimer.stop(); if (!dock.shown) dwellTimer.restart(); }
                else if (!dock.edgeHovered) dwellTimer.stop();
            }
        }
    }

    // Handle line: 64×4 capsule, 4 px above the edge; accent when an app needs attention.
    Rectangle {
        id: handle
        visible: Settings.autohide && !dock.shown
        width: Theme.dockHandleWidth
        height: Theme.dockHandleHeight
        radius: height / 2
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Theme.dockHandleGap }
        color: dock.anyUrgent ? Theme.accent : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, Theme.dockHandleAlpha)
        Accessible.ignored: true
    }

    // ---- the dock -------------------------------------------------------------
    Item {
        id: island
        readonly property real fullWidth: row.implicitWidth + Theme.dockPadding * 2
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Theme.dockBottomGap }
        // grows out of the handle line: first wider, then taller (design 37, motion "Keim")
        width: dock.shown ? fullWidth : Theme.dockHandleWidth
        height: dock.shown ? Theme.dockHeight : Theme.dockHandleHeight
        opacity: dock.shown || !Settings.autohide ? 1 : 0
        // resting on the handle line reveals the dock too (same dwell as the edge zone)
        HoverHandler {
            id: islandHover
            onHoveredChanged: {
                if (hovered) { hideTimer.stop(); if (!dock.shown) dwellTimer.restart(); }
                else { dwellTimer.stop(); hideTimer.restart(); }
            }
        }

        Behavior on width { enabled: !Settings.eco; NumberAnimation { duration: dock.shown ? Theme.dockShowWidthMs : Theme.durationExitShort; easing.type: Easing.BezierSpline; easing.bezierCurve: dock.shown ? Theme.easing : Theme.easingExit } }
        Behavior on height {
            enabled: !Settings.eco
            SequentialAnimation {
                PauseAnimation { duration: dock.shown ? Theme.dockShowHeightDelayMs : 0 }
                NumberAnimation { duration: dock.shown ? Theme.dockShowHeightMs : Theme.dockHideMs; easing.type: Easing.BezierSpline; easing.bezierCurve: dock.shown ? Theme.easing : Theme.easingExit }
            }
        }

        // Material: lens at rest; opaque while any popup is open (≤ 3 glass surfaces, rule 22).
        LiquidGlass {
            anchors.fill: parent
            radius: height / 2
            wallpaper: dock.wallpaper
            screen: dock.screen
            screenPos: Qt.point((dock.screen.width - island.width) / 2, dock.screen.height - Theme.dockBottomGap - island.height)
            eco: Settings.eco || Settings.openPopups > 0
        }

        Accessible.role: Accessible.ToolBar
        Accessible.name: qsTr("Dock")

        Row {
            id: row
            anchors.centerIn: parent
            opacity: dock.shown ? 1 : 0
            Behavior on opacity {
                enabled: !Settings.eco
                SequentialAnimation {
                    PauseAnimation { duration: dock.shown ? Theme.dockShowIconsDelayMs : 0 }
                    NumberAnimation { duration: dock.shown ? Theme.dockShowIconsMs : Theme.dockHideIconsMs; easing.type: Easing.BezierSpline; easing.bezierCurve: dock.shown ? Theme.easing : Theme.easingExit }
                }
            }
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
                        Keys.onPressed: event => dock.navigate(event, index, modelData)
                    }
                }
            }
            Item { width: tasks.groups.others.length > 0 ? Theme.taskbarGroupGap : 0; height: 1 }
            Row {
                Accessible.role: Accessible.Grouping
                Accessible.name: qsTr("Other open apps")
                Repeater {
                    id: otherRepeater
                    model: tasks.groups.others
                    delegate: AppButton {
                        required property var modelData
                        required property int index
                        group: modelData; taskModel: tasks
                        position: tasks.groups.pinned.length + index + 1; total: tasks.groups.all.length
                        onShowWindows: windowList.openFor(this, modelData)
                        onShowMenu: menu.openFor(this, modelData)
                        Keys.onPressed: event => dock.navigate(event, tasks.groups.pinned.length + index, modelData)
                    }
                }
            }
        }
    }

    // Arrows (mirrored for RTL), Home/End, Alt+arrow moves a pin, Esc leaves.
    function navigate(event, i, group) {
        const n = tasks.groups.all.length;
        const rtl = Qt.application.layoutDirection === Qt.RightToLeft;
        const next = rtl ? Qt.Key_Left : Qt.Key_Right, prev = rtl ? Qt.Key_Right : Qt.Key_Left;
        if ((event.modifiers & Qt.AltModifier) && group.pinned && (event.key === next || event.key === prev)) {
            Settings.movePin(group.id, event.key === next ? 1 : -1);
        } else if (event.key === next) buttonAt((i + 1) % n)?.forceActiveFocus();
        else if (event.key === prev) buttonAt((i - 1 + n) % n)?.forceActiveFocus();
        else if (event.key === Qt.Key_Home) buttonAt(0)?.forceActiveFocus();
        else if (event.key === Qt.Key_End) buttonAt(n - 1)?.forceActiveFocus();
        else if (event.key === Qt.Key_Escape) { dock.keyboardActive = false; hideTimer.restart(); }
        else return;
        event.accepted = true;
    }

    // ---- window list (titles are content, rule 20) ----------------------------
    PopupWindow {
        id: windowList
        property var group: null
        anchor.window: dock
        anchor.edges: Edges.Top
        anchor.gravity: Edges.Top
        anchor.margins.top: -Theme.dockPopupGap
        implicitWidth: Theme.taskbarListWidth
        implicitHeight: Math.min(group ? group.windows.length : 0, Theme.taskbarListMaxRows) * Theme.taskbarListRow + Theme.space * 2
        color: "transparent"
        function openFor(item, g) { group = g; anchor.item = item; visible = true; }
        Rectangle {
            anchors.fill: parent
            radius: Theme.taskbarPopupRadius
            color: "transparent"
            LiquidGlass { anchors.fill: parent; radius: Theme.taskbarPopupRadius; forceOverlay: true }   // Linse, overlay over windows
            // grows out of the icon: scale .96 → 1 + fade, 200 ms
            scale: windowList.visible ? 1 : 0.96
            transformOrigin: Item.Bottom
            Behavior on scale { enabled: !Settings.eco; NumberAnimation { duration: windowList.visible ? Theme.taskbarDurOpen : Theme.durationExit; easing.type: Easing.BezierSpline; easing.bezierCurve: windowList.visible ? Theme.easing : Theme.easingExit } }
            ListView {
                anchors.fill: parent
                anchors.margins: Theme.space
                clip: true
                model: windowList.group ? windowList.group.windows : []
                // Rule 24: popup 24 → row 16 (8 px inset) → close button 8 (8 px inset)
                delegate: AbstractButton {
                    id: winRow
                    required property var modelData
                    width: ListView.view.width
                    height: Theme.taskbarListRow
                    hoverEnabled: true
                    leftPadding: Theme.space * 2
                    rightPadding: Theme.space
                    Accessible.name: modelData.title
                    onClicked: { modelData.activate(); windowList.visible = false; }
                    background: Rectangle {
                        radius: Theme.radiusRow
                        color: winRow.modelData.activated ? Theme.surface : winRow.hovered ? Theme.line : "transparent"
                    }
                    contentItem: Item {
                        Text {
                            anchors { left: parent.left; right: closeBtn.left; rightMargin: Theme.space; verticalCenter: parent.verticalCenter }
                            text: winRow.modelData.title
                            elide: Text.ElideRight
                            color: Theme.text; font.family: Theme.fontUi; font.pixelSize: Theme.sizeBody
                        }
                        // visible 32 × 32, radius 8 (rule 24); click area 40 (Bausteine)
                        AbstractButton {
                            id: closeBtn
                            width: Theme.behaviorHitMin; height: Theme.behaviorHitMin
                            anchors { right: parent.right; rightMargin: -4; verticalCenter: parent.verticalCenter }
                            hoverEnabled: true
                            visible: winRow.hovered || activeFocus
                            Accessible.name: qsTr("Close window")
                            onClicked: winRow.modelData.close()
                            background: Item { Rectangle {
                                anchors.centerIn: parent
                                width: Theme.sizeCompact; height: Theme.sizeCompact
                                radius: Theme.radiusInner
                                color: closeBtn.hovered ? Theme.line : "transparent"
                            } }
                            contentItem: Image {
                                source: Qt.resolvedUrl("../icons/16/stop.svg")
                                sourceSize: Qt.size(16, 16)
                                fillMode: Image.Pad
                            }
                            Tip { shown: closeBtn.hovered; text: qsTr("Close window") }
                        }
                    }
                }
            }
        }
    }

    // ---- context menu (text allowed in menus) ---------------------------------
    PopupWindow {
        id: menu
        property var group: null
        anchor.window: dock
        anchor.edges: Edges.Top
        anchor.gravity: Edges.Top
        anchor.margins.top: -Theme.dockPopupGap
        implicitWidth: Theme.taskbarMenuWidth
        implicitHeight: menuColumn.implicitHeight + Theme.space * 2
        color: "transparent"
        function openFor(item, g) { group = g; anchor.item = item; visible = true; }
        Rectangle {
            anchors.fill: parent
            radius: Theme.taskbarPopupRadius
            color: "transparent"
            LiquidGlass { anchors.fill: parent; radius: Theme.taskbarPopupRadius; forceOverlay: true }   // Linse, overlay over windows
            Column {
                id: menuColumn
                anchors.fill: parent
                anchors.margins: Theme.space
                MenuItem {
                    width: parent.width; height: Theme.taskbarMenuRow
                    leftPadding: Theme.space * 2; rightPadding: Theme.space
                    background: Rectangle { radius: Theme.radiusRow; color: parent.highlighted || parent.hovered ? Theme.line : "transparent" }
                    text: qsTr("New window")
                    onClicked: { tasks.newWindow(menu.group); menu.visible = false; }
                }
                MenuItem {
                    width: parent.width; height: Theme.taskbarMenuRow
                    leftPadding: Theme.space * 2; rightPadding: Theme.space
                    background: Rectangle { radius: Theme.radiusRow; color: parent.highlighted || parent.hovered ? Theme.line : "transparent" }
                    text: menu.group && menu.group.pinned ? qsTr("Unpin from dock") : qsTr("Pin to dock")
                    onClicked: { menu.group.pinned ? Settings.unpin(menu.group.id) : Settings.pin(menu.group.id); menu.visible = false; }
                }
                MenuItem {
                    width: parent.width; height: Theme.taskbarMenuRow
                    leftPadding: Theme.space * 2; rightPadding: Theme.space
                    background: Rectangle { radius: Theme.radiusRow; color: parent.highlighted || parent.hovered ? Theme.line : "transparent" }
                    visible: menu.group !== null && menu.group.windows.length > 0
                    text: menu.group ? qsTr("Close %n window(s)", "", menu.group.windows.length) : ""
                    onClicked: { tasks.closeAll(menu.group); menu.visible = false; }
                }
            }
        }
    }
}
