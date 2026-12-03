// Runtime settings. Eco mode is read from the same flag file the `debsecos-eco` script writes.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property bool eco: false
    property int batteryPercent: 100
    property bool onBattery: false
    // Rule 22: glass off in Eco mode and on battery below 20 %
    readonly property bool glassAllowed: !eco && !(onBattery && batteryPercent < 20)

    FileView {
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/debsecos/eco"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.eco = text().trim() === "1"
        onLoadFailed: root.eco = false
    }
}
