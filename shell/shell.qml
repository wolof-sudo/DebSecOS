// DebSecOS shell – entry point (Quickshell).
// Theme.qml is generated into components/ at package build time (theme/generator).
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "components"
import "modules"

ShellRoot {
    Variants {
        model: Quickshell.screens

        Scope {
            id: perScreen
            required property var modelData

            // The shell draws the wallpaper itself, so the glass shader can refract it.
            PanelWindow {
                id: background
                screen: perScreen.modelData
                WlrLayershell.layer: WlrLayer.Background
                WlrLayershell.namespace: "debsecos-wallpaper"
                exclusionMode: ExclusionMode.Ignore
                anchors { top: true; bottom: true; left: true; right: true }
                color: Theme.bg
                Image {
                    id: wallpaper
                    anchors.fill: parent
                    source: "file:///usr/share/debsecos/wallpapers/default.png"
                    // decode at screen size, not at the file's 2560×1440 (scripts/shell-ram.sh)
                    sourceSize: Qt.size(width, height)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                }
            }

            Bar { screen: perScreen.modelData; wallpaper: wallpaper }
            Capsule { screen: perScreen.modelData; wallpaper: wallpaper }
            Dock { id: dock; screen: perScreen.modelData; wallpaper: wallpaper }
            DockEdge { dock: dock }
            ControlCenter { modelData: perScreen.modelData }
        }
    }

    // Activity Capsule for helpers:  quickshell ipc -p /usr/share/debsecos/shell call capsule status 3
    IpcHandler {
        target: "capsule"
        function status(text: string): void { Settings.capsuleStatus = text; if (text === "") Settings.capsuleOpen = false; }
        function open(): void { Settings.capsuleOpen = true; }
        function close(): void { Settings.capsuleOpen = false; }
    }

    GlobalShortcut { name: "controlcenter"; onPressed: Settings.toggleControlCenter(Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "") }
    IpcHandler {
        target: "controlcenter"
        function toggle(): void { Settings.toggleControlCenter(Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""); }
    }

    Launcher { id: launcher }
    Prompt { }
    WindowsApps { }
    LockScreen { }
}
