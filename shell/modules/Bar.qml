// Top bar: workspaces left, status icons right, clock centre-right. Icons only (rule 20).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Services.UPower
import "../components"

PanelWindow {
    id: bar
    property Item wallpaper
    anchors { top: true; left: true; right: true }
    implicitHeight: Theme.space * 5
    color: "transparent"
    WlrLayershell.namespace: "debsecos-bar"
    margins { top: Theme.space; left: Theme.space; right: Theme.space }

    LiquidGlass {
        id: surface
        anchors.fill: parent
        radius: height / 2
        wallpaper: bar.wallpaper
        screen: bar.screen
        screenPos: Qt.point(Theme.space, Theme.space)
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Theme.space * 2
        anchors.rightMargin: Theme.space * 2
        spacing: Theme.space

        Repeater {
            model: Hyprland.workspaces
            delegate: Rectangle {
                required property var modelData
                width: modelData.focused ? Theme.space * 3 : Theme.space
                height: Theme.space
                radius: height / 2
                color: modelData.focused ? Theme.accent : Theme.textMuted
                Accessible.name: qsTr("Workspace %1").arg(modelData.id)
                Behavior on width { enabled: !Settings.eco; NumberAnimation { duration: Theme.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easing } }
                MouseArea { anchors.fill: parent; onClicked: modelData.activate() }
            }
        }

        Item { Layout.fillWidth: true }

        // Screen sharing is always visible while it happens (security research, item 6)
        IconButton {
            iconName: "screenshare"; label: qsTr("Your screen is being shared")
            visible: SecurityState.screenShared
            size: Theme.sizeInline
            danger: true
        }
        // Quiet hint after a security update; never a forced restart
        IconButton {
            iconName: "restart"; label: qsTr("Restart to finish updates")
            visible: SecurityState.rebootRequired
            size: Theme.sizeInline
        }
        // Status icons open the control center on this screen
        IconButton { size: Theme.sizeInline; iconName: "wifi"; label: qsTr("Network"); onClicked: Settings.toggleControlCenter(bar.screen.name) }
        IconButton { size: Theme.sizeInline; iconName: "volume"; label: qsTr("Sound"); onClicked: Settings.toggleControlCenter(bar.screen.name) }
        IconButton {
            size: Theme.sizeInline; iconName: "battery"
            visible: UPower.displayDevice !== null && UPower.displayDevice.isLaptopBattery
            label: visible ? qsTr("Battery %1 %").arg(Math.round(UPower.displayDevice.percentage <= 1 ? UPower.displayDevice.percentage * 100 : UPower.displayDevice.percentage)) : ""
            onClicked: Settings.toggleControlCenter(bar.screen.name)
        }

        Text {
            id: clock
            font.family: Theme.fontUi
            font.pixelSize: Theme.sizeBody
            font.features: { "tnum": 1 }
            color: Theme.text
            text: Qt.formatTime(new Date(), Qt.locale().timeFormat(Locale.ShortFormat))
            Timer { interval: 10000; running: true; repeat: true; onTriggered: clock.text = Qt.formatTime(new Date(), Qt.locale().timeFormat(Locale.ShortFormat)) }
        }
    }
}
