// One lock surface per screen (design screen "Sperre", 1920×1080): soft wallpaper, time and date,
// one glass card with avatar, name and password field, power buttons bottom right.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../components"

WlSessionLockSurface {
    id: surface
    required property var ctx              // LockScreen
    color: Theme.bg

    // Soft wallpaper: decoded at a tiny size and scaled up (bilinear) – a blur that costs nothing
    Image {
        anchors.fill: parent
        source: "file:///usr/share/debsecos/wallpapers/default.png"
        sourceSize: Qt.size(96, 54)
        fillMode: Image.PreserveAspectCrop
        smooth: true
        asynchronous: true
    }
    Rectangle { anchors.fill: parent; color: Theme.bg; opacity: 0.35 }

    Process { id: power }
    function run(cmd) { power.command = cmd; power.running = true; }

    ColumnLayout {
        anchors.centerIn: parent
        spacing: Theme.space * 4

        ColumnLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: Theme.space
            Text {
                id: time
                Layout.alignment: Qt.AlignHCenter
                font { family: Theme.fontUi; pixelSize: Theme.sizeTitle; weight: Font.DemiBold; features: { "tnum": 1 } }
                color: Theme.text
            }
            Text {
                id: date
                Layout.alignment: Qt.AlignHCenter
                font { family: Theme.fontUi; pixelSize: Theme.sizeBody }
                color: Theme.textMuted
            }
            Timer {
                interval: 10000; repeat: true; triggeredOnStart: true
                running: surface.visible
                onTriggered: {
                    const now = new Date();
                    time.text = Qt.formatTime(now, Qt.locale().timeFormat(Locale.ShortFormat));
                    date.text = now.toLocaleDateString(Qt.locale(), "dddd, d MMMM");
                }
            }
        }

        Item {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: card.width; implicitHeight: card.height

            Item {
                id: card
                width: Theme.space * 48                       // 384
                height: content.implicitHeight + Theme.space * 7   // 32 top, 24 bottom

                // Plain glass fill: a ShaderEffect inside the lock surface crashed Quickshell 0.3
                // (reproduced under sway in the shell-load CI job)
                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radiusCard
                    color: Qt.rgba(Theme.glassTint.r, Theme.glassTint.g, Theme.glassTint.b, Theme.glassFillAlpha)
                    border { width: 1; color: Qt.rgba(1, 1, 1, Theme.glassHighlight / 2) }
                }

                ColumnLayout {
                    id: content
                    anchors { left: parent.left; right: parent.right; top: parent.top
                              leftMargin: Theme.space * 3; rightMargin: Theme.space * 3; topMargin: Theme.space * 4 }
                    spacing: Theme.space * 3

                    ColumnLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: Theme.space * 2
                        Rectangle {                           // avatar: accent ring 72, face 56
                            Layout.alignment: Qt.AlignHCenter
                            implicitWidth: Theme.space * 9; implicitHeight: implicitWidth
                            radius: width / 2
                            color: "transparent"
                            border { width: 1.5; color: Theme.accent }
                            Rectangle {
                                anchors.centerIn: parent
                                width: Theme.space * 7; height: width; radius: width / 2
                                color: Theme.surfaceRaised
                                Image { anchors.centerIn: parent; source: Qt.resolvedUrl("../icons/user.svg"); sourceSize: Qt.size(24, 24) }
                            }
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: Quickshell.env("USER") || ""
                            font { family: Theme.fontUi; pixelSize: Theme.sizeBody; weight: Font.DemiBold }
                            color: Theme.text
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theme.space
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: Theme.sizeLarge
                            radius: Theme.radiusRow
                            color: Qt.rgba(1, 1, 1, 0.08)
                            border { width: 1; color: surface.ctx.message !== "" ? Theme.danger : field.activeFocus ? Theme.accent : "transparent" }
                            TextInput {
                                id: field
                                anchors { fill: parent; leftMargin: Theme.space * 2; rightMargin: Theme.space * 2 }
                                verticalAlignment: TextInput.AlignVCenter
                                echoMode: TextInput.Password
                                focus: true
                                readOnly: surface.ctx.checking
                                color: Theme.text
                                font { family: Theme.fontUi; pixelSize: Theme.sizeBody }
                                Accessible.name: qsTr("Password")
                                onTextEdited: surface.ctx.password = text
                                Keys.onReturnPressed: surface.ctx.submit()
                                Keys.onEnterPressed: surface.ctx.submit()
                                Keys.onEscapePressed: surface.ctx.password = ""
                                Connections {
                                    target: surface.ctx
                                    function onPasswordChanged() { if (field.text !== surface.ctx.password) field.text = surface.ctx.password; }
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: field.text === ""
                                    text: qsTr("Password")
                                    color: Theme.textMuted
                                    font: field.font
                                }
                            }
                        }
                        IconButton {
                            iconName: "arrow"; label: qsTr("Unlock")
                            primary: true
                            enabled: !surface.ctx.checking
                            onClicked: surface.ctx.submit()
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        Layout.topMargin: -Theme.space * 2
                        visible: text !== ""
                        text: surface.ctx.message
                        wrapMode: Text.Wrap
                        horizontalAlignment: Text.AlignHCenter
                        color: Theme.danger
                        font { family: Theme.fontUi; pixelSize: Theme.sizeSmall }
                        Accessible.role: Accessible.AlertMessage
                    }
                }

                // Wrong password: short shake (off in Eco and with reduced motion)
                SequentialAnimation {
                    id: shake
                    NumberAnimation { target: card; property: "x"; to: -12; duration: 50 }
                    NumberAnimation { target: card; property: "x"; to: 10; duration: 70 }
                    NumberAnimation { target: card; property: "x"; to: -6; duration: 70 }
                    NumberAnimation { target: card; property: "x"; to: 0; duration: 60 }
                }
                Connections {
                    target: surface.ctx
                    function onShakesChanged() { if (!Settings.eco && !Settings.reduceMotion) shake.restart(); }
                }
            }
        }
    }

    RowLayout {
        anchors { right: parent.right; bottom: parent.bottom; rightMargin: Theme.space * 4; bottomMargin: Theme.space * 3 }
        spacing: Theme.space
        IconButton { iconName: "sleep"; label: qsTr("Sleep"); size: Theme.sizeLarge; onClicked: surface.run(["systemctl", "suspend"]) }
        IconButton { iconName: "restart"; label: qsTr("Restart"); size: Theme.sizeLarge; onClicked: surface.run(["systemctl", "reboot"]) }
        IconButton { iconName: "power"; label: qsTr("Shut down"); size: Theme.sizeLarge; onClicked: surface.run(["systemctl", "poweroff"]) }
    }
}
