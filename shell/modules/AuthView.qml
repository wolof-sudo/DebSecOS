// The sign-in view shared by the lock screen (LockSurface) and the login screen (greeter.qml),
// design screen "Sperre": soft wallpaper, time and date, one glass card with avatar, name and
// password field, power buttons bottom right. Lock and login look the same on purpose: one
// picture of "this computer is waiting for you", whether it was just switched on or locked.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../components"

Item {
    id: view
    // shared state (LockScreen or the greeter): password, checking, message, shakes
    required property var ctx
    property string userName: ""
    property bool canSwitchUser: false     // greeter with more than one account
    property bool showCard: true           // only one screen shows the card, the others the clock
    property string submitLabel: qsTr("Unlock")
    signal switchUser()

    // Soft wallpaper: decoded at a tiny size and scaled up (bilinear) – a blur that costs nothing
    Rectangle { anchors.fill: parent; color: Theme.bg }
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
                font { family: Theme.fontUi; pixelSize: Theme.sizeTitle; letterSpacing: Theme.trackingTitle; weight: Font.DemiBold; features: { "tnum": 1 } }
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
                running: true      // not the window's visible: reading it while a lock surface is created crashes Quickshell 0.3 (null window, gdb in shell-load CI)
                onTriggered: {
                    const now = new Date();
                    time.text = Qt.formatTime(now, Qt.locale().timeFormat(Locale.ShortFormat));
                    date.text = now.toLocaleDateString(Qt.locale(), "dddd, d MMMM");
                }
            }
        }

        Item {
            Layout.alignment: Qt.AlignHCenter
            visible: view.showCard
            implicitWidth: card.width; implicitHeight: card.height

            Item {
                id: card
                width: Theme.space * 48                       // 384
                height: content.implicitHeight + Theme.space * 7   // 32 top, 24 bottom

                LiquidGlass { anchors.fill: parent; radius: Theme.radiusCard; forceOverlay: true }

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
                        // name; with several accounts a chevron next to it picks the next one
                        Item {
                            Layout.alignment: Qt.AlignHCenter
                            implicitWidth: name.implicitWidth; implicitHeight: Math.max(name.implicitHeight, Theme.sizeCompact)
                            Text {
                                id: name
                                anchors.centerIn: parent
                                text: view.userName
                                font { family: Theme.fontUi; pixelSize: Theme.sizeBody; weight: Font.DemiBold }
                                color: Theme.text
                            }
                            IconButton {
                                visible: view.canSwitchUser
                                anchors { left: name.right; leftMargin: Theme.space / 2; verticalCenter: parent.verticalCenter }
                                iconName: "chevron"; label: qsTr("Other user")
                                size: Theme.sizeCompact
                                enabled: !view.ctx.checking
                                onClicked: { view.switchUser(); field.forceActiveFocus(); }
                            }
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
                            border { width: 1; color: view.ctx.message !== "" ? Theme.danger : field.activeFocus ? Theme.accent : "transparent" }
                            TextInput {
                                id: field
                                anchors { fill: parent; leftMargin: Theme.space * 2; rightMargin: Theme.space * 2 }
                                verticalAlignment: TextInput.AlignVCenter
                                echoMode: TextInput.Password
                                focus: view.showCard
                                readOnly: view.ctx.checking
                                color: Theme.text
                                font { family: Theme.fontUi; pixelSize: Theme.sizeBody }
                                Accessible.name: qsTr("Password")
                                onTextEdited: view.ctx.password = text
                                Keys.onReturnPressed: view.ctx.submit()
                                Keys.onEnterPressed: view.ctx.submit()
                                Keys.onEscapePressed: view.ctx.password = ""
                                Connections {
                                    target: view.ctx
                                    function onPasswordChanged() { if (field.text !== view.ctx.password) field.text = view.ctx.password; }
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
                            iconName: "arrow"; label: view.submitLabel
                            primary: true
                            enabled: !view.ctx.checking
                            onClicked: view.ctx.submit()
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        Layout.topMargin: -Theme.space * 2
                        visible: text !== ""
                        text: view.ctx.message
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
                    target: view.ctx
                    function onShakesChanged() { if (!Settings.eco && !Settings.reduceMotion) shake.restart(); }
                }
            }
        }
    }

    RowLayout {
        visible: view.showCard
        anchors { right: parent.right; bottom: parent.bottom; rightMargin: Theme.space * 4; bottomMargin: Theme.space * 3 }
        spacing: Theme.space
        IconButton { iconName: "sleep"; label: qsTr("Sleep"); size: Theme.sizeLarge; onClicked: view.run(["systemctl", "suspend"]) }
        IconButton { iconName: "restart"; label: qsTr("Restart"); size: Theme.sizeLarge; onClicked: view.run(["systemctl", "reboot"]) }
        IconButton { iconName: "power"; label: qsTr("Shut down"); size: Theme.sizeLarge; onClicked: view.run(["systemctl", "poweroff"]) }
    }
}
