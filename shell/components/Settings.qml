// Runtime settings.
// - Eco mode: flag file written by `debsecos-eco`.
// - Shell options (rule 23: only on/off values): ~/.config/debsecos/shell.json
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property bool eco: false
    property int batteryPercent: 100
    property bool batteryPowered: false
    // Rule 22: glass off in Eco mode and on battery below 20 %
    readonly property bool glassAllowed: !eco && !(batteryPowered && batteryPercent < 20)

    // Number of open shell popups (launcher, control center, dock lists). The dock turns opaque
    // while one is open, so never more than 3 glass surfaces are visible (rule 22, dock proposal).
    property int openPopups: 0
    // Control center: name of the screen it is open on, "" = closed
    property string controlCenterScreen: ""
    function toggleControlCenter(screenName) { controlCenterScreen = controlCenterScreen === screenName ? "" : screenName; }

    // Activity Capsule (rules 11–16): status word/number and open state, set over IPC
    property string capsuleStatus: ""
    property bool capsuleOpen: false

    // User options – the only two the taskbar has (design 30a, rule 23)
    property alias taskbarEnabled: shellConfig.taskbarEnabled
    property alias autohide: shellConfig.autohide
    property alias pins: shellConfig.pins
    property alias magnify: shellConfig.magnify
    property alias hiddenApps: shellConfig.hiddenApps
    property alias reduceMotion: shellConfig.reduceMotion
    // Dock magnification (rule 23, D15): user setting, never in Eco or with reduced motion
    readonly property bool magnifyActive: magnify && !eco && !reduceMotion

    function pin(id) {
        if (!shellConfig.pins.includes(id)) shellConfig.pins = shellConfig.pins.concat([id]);
    }
    function unpin(id) {
        shellConfig.pins = shellConfig.pins.filter(p => p !== id);
    }
    function movePin(id, delta) {
        const p = shellConfig.pins.slice();
        const i = p.indexOf(id), j = i + delta;
        if (i < 0 || j < 0 || j >= p.length) return;
        p.splice(i, 1);
        p.splice(j, 0, id);
        shellConfig.pins = p;
    }

    FileView {
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/debsecos/eco"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.eco = text().trim() === "1"
        onLoadFailed: root.eco = false
    }

    FileView {
        path: Quickshell.env("HOME") + "/.config/debsecos/shell.json"
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        onLoadFailed: error => { if (error === FileViewError.FileNotFound) writeAdapter(); }

        JsonAdapter {
            id: shellConfig
            property bool taskbarEnabled: true
            property bool autohide: true      // owner: dock hides by default
            // desktop entry ids, in order
            property list<string> pins: ["firefox-esr", "thunar", "foot", "debsecos-mirror"]
            property bool magnify: false      // owner: hover magnification off by default
            property bool reduceMotion: false
            // Launcher hides these (helpers the user should never see: Bottles behind .exe files, foot's
            // client/server entries next to "Foot" – one app per job)
            property list<string> hiddenApps: ["com.usebottles.bottles", "footclient", "foot-server"]
        }
    }
}
