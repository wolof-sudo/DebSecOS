// Activity Capsule (rules 11–16): a floating pill that first grows wider, then taller.
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"

PanelWindow {
    id: win
    property Item wallpaper
    // Shared state in Settings, so helpers can drive it over IPC (shell.qml, target "capsule")
    readonly property bool open: Settings.capsuleOpen
    readonly property string status: Settings.capsuleStatus   // one word or number (rule 11)
    property color signal: Theme.accent

    anchors { top: true }
    margins.top: Theme.space * 6 + Theme.capsuleTopGap
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "debsecos-capsule"
    color: "transparent"
    implicitWidth: Theme.capsuleWidthOpen
    implicitHeight: Theme.capsuleHeightOpen
    visible: status !== "" || open
    mask: Region { item: pill }

    Item {
        id: pill
        anchors.horizontalCenter: parent.horizontalCenter
        // width and height both come from the state, so the transitions can animate them
        // (a plain binding on width was overwritten by the animation: open stayed narrow)
        width: Theme.capsuleWidthClosed
        height: Theme.capsuleHeight
        states: State {
            name: "open"; when: win.open
            PropertyChanges { pill.width: Theme.capsuleWidthOpen; pill.height: Theme.capsuleHeightOpen }
        }
        // wider first, then taller (rule 12)
        transitions: [
            Transition {
                to: "open"; enabled: !Settings.eco
                SequentialAnimation {
                    NumberAnimation { target: pill; property: "width"; duration: Theme.duration * 0.6; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easing }
                    NumberAnimation { target: pill; property: "height"; duration: Theme.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easing }
                }
            },
            Transition {
                from: "open"; enabled: !Settings.eco
                SequentialAnimation {
                    // closing uses "Rueckzug" (rule 9, D19)
                    NumberAnimation { target: pill; property: "height"; duration: Theme.durationExit; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easingExit }
                    NumberAnimation { target: pill; property: "width"; duration: Theme.durationExitShort; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easingExit }
                }
            }
        ]

        LiquidGlass {
            anchors.fill: parent
            radius: win.open ? Theme.radiusCapsuleOuter : height / 2
            wallpaper: win.wallpaper
            screen: win.screen
            screenPos: Qt.point((win.screen.width - pill.width) / 2, win.margins.top)
        }

        Row {
            visible: !win.open
            anchors.centerIn: parent
            spacing: Theme.space
            Rectangle { width: Theme.space; height: Theme.space; radius: 4; color: win.signal; anchors.verticalCenter: parent.verticalCenter }
            Text {
                text: win.status
                color: Theme.text
                font.family: Theme.fontUi
                font.pixelSize: Theme.sizeBody
                font.features: { "tnum": 1 }
            }
        }

        MouseArea { anchors.fill: parent; onClicked: Settings.capsuleOpen = !Settings.capsuleOpen }
    }
}
