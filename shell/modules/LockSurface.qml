// One lock surface per screen. The view itself (design screen "Sperre") is AuthView, shared
// with the login screen (greeter.qml).
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"

WlSessionLockSurface {
    id: surface
    required property var ctx              // LockScreen
    color: Theme.bg

    AuthView {
        anchors.fill: parent
        ctx: surface.ctx
        userName: Quickshell.env("USER") || ""
    }
}
