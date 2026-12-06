// Control center (design screen "Kontrollzentrum", 416 wide): quick toggles, network, volume and
// brightness, battery. Opens from the bar's status icons or Super+C, on that screen only.
// Rows show only what the machine has: no VPN tile without a VPN connection, no brightness
// without a backlight, no battery line on a desktop. Network state is read only while open.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import "../components"

PanelWindow {
    id: cc
    required property var modelData        // ShellScreen (Variants)
    screen: modelData
    visible: Settings.controlCenterScreen === modelData.name
    onVisibleChanged: {
        Settings.openPopups += visible ? 1 : -1;
        if (visible) { net.refresh(); light.refresh(); }
        else { scanResult = []; scanState = ""; }
    }
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "debsecos-controlcenter"
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    function close() { Settings.controlCenterScreen = ""; }
    function run(cmd) { runner.command = cmd; runner.running = true; }
    Process { id: runner; onExited: net.refresh() }

    MouseArea { anchors.fill: parent; onClicked: cc.close() }

    // ---- network (NetworkManager over nmcli; polled every 5 s while open) ----
    QtObject {
        id: net
        property bool wifiOn: false
        property string name: ""          // active connection
        property string detail: ""        // second line: security and signal, or "Wired"
        property string vpnName: ""       // first VPN/WireGuard connection, "" = none configured
        property bool vpnOn: false
        function refresh() { netProc.running = true; }
    }
    Process {
        id: netProc
        command: ["sh", "-c", "nmcli -t -f WIFI g; echo --; nmcli -t -f ACTIVE,SSID,SECURITY,SIGNAL dev wifi 2>/dev/null | grep '^yes'; echo --; nmcli -t -f TYPE,STATE,CONNECTION dev; echo --; nmcli -t -f NAME,TYPE,ACTIVE c"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.split("--\n");
                if (parts.length < 4) return;
                net.wifiOn = parts[0].trim() === "enabled";
                const wifi = parts[1].trim().split("\n")[0].split(":");
                const wired = parts[2].split("\n").map(l => l.split(":")).find(f => f[0] === "ethernet" && f[1] === "connected");
                if (wifi.length >= 4 && wifi[0] === "yes") {
                    net.name = wifi[1];
                    net.detail = (wifi[2] === "" ? qsTr("Open network") : wifi[2]) + "\n" + qsTr("Signal %1 %").arg(wifi[3]);
                } else if (wired) {
                    net.name = wired[2]; net.detail = qsTr("Wired");
                } else {
                    net.name = qsTr("Not connected"); net.detail = "";
                }
                const vpns = parts[3].split("\n").map(l => l.split(":")).filter(f => f[1] === "vpn" || f[1] === "wireguard");
                const active = vpns.find(f => f[2] === "yes");
                net.vpnName = active ? active[0] : vpns.length ? vpns[0][0] : "";
                net.vpnOn = !!active;
            }
        }
    }
    Timer { interval: 5000; repeat: true; running: cc.visible; onTriggered: net.refresh() }

    // ---- devices on this network: only on request (active scan, docs/integration.md) ----
    property var scanResult: []
    property string scanState: ""         // "", "busy", "done", "error"
    Process {
        id: scan
        command: ["debsecos-netscan"]
        stdout: StdioCollector { onStreamFinished: cc.scanResult = text.trim() === "" ? [] : text.trim().split("\n").map(l => l.split("\t")) }
        stderr: StdioCollector { id: scanErr }
        onExited: code => cc.scanState = code === 0 ? "done" : "error"
    }

    // ---- brightness (brightnessctl; hidden without a backlight) ----
    QtObject {
        id: light
        property bool present: false
        property real value: 0
        function refresh() { lightProc.running = true; }
        function set(v) { value = v; cc.run(["brightnessctl", "-q", "set", Math.max(1, Math.round(v * 100)) + "%"]); }
    }
    Process {
        id: lightProc
        command: ["brightnessctl", "-m", "-c", "backlight"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split(",");
                light.present = f.length >= 4 && f[1] === "backlight";
                if (light.present) light.value = parseInt(f[3]) / 100;
            }
        }
        onExited: code => { if (code !== 0) light.present = false; }
    }

    // ---- sound (PipeWire default output) ----
    readonly property var sink: Pipewire.defaultAudioSink
    PwObjectTracker { objects: cc.sink ? [cc.sink] : [] }

    // ---- battery (UPower) ----
    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery !== null && battery.isLaptopBattery
    readonly property int batteryPercent: !hasBattery ? 0 : Math.round(battery.percentage <= 1 ? battery.percentage * 100 : battery.percentage)

    Item {
        id: panel
        width: Theme.space * 52                        // 416
        height: column.implicitHeight + Theme.space * 2
        anchors { top: parent.top; right: parent.right; topMargin: Theme.space * 7; rightMargin: Theme.space }
        focus: true
        Keys.onEscapePressed: cc.close()
        MouseArea { anchors.fill: parent }             // clicks inside do not close

        LiquidGlass { anchors.fill: parent; radius: Theme.radiusCard; forceOverlay: true }

        // Rule 24: card 24 → tiles and groups 16 (8 px inset)
        ColumnLayout {
            id: column
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.space }
            spacing: Theme.space

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.space
                ControlTile {
                    iconName: "wifi"; label: qsTr("Wi-Fi")
                    checked: net.wifiOn
                    onClicked: cc.run(["nmcli", "radio", "wifi", net.wifiOn ? "off" : "on"])
                }
                ControlTile {
                    visible: net.vpnName !== ""
                    iconName: "shield"
                    label: net.vpnOn ? qsTr("VPN, %1").arg(net.vpnName) : qsTr("VPN")
                    checked: net.vpnOn
                    onClicked: cc.run(["nmcli", "connection", net.vpnOn ? "down" : "up", net.vpnName])
                }
                ControlTile {
                    iconName: "eco"; label: qsTr("Eco mode")
                    checked: Settings.eco
                    onClicked: cc.run(["debsecos-eco", "toggle"])
                }
            }

            // Network group
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: netColumn.implicitHeight + Theme.space * 2
                radius: Theme.radiusRow
                color: Theme.surfaceRaised
                ColumnLayout {
                    id: netColumn
                    anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: Theme.space }
                    spacing: 0
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: Theme.space * 2; Layout.rightMargin: Theme.space * 2
                        Layout.minimumHeight: Theme.sizeLarge
                        ColumnLayout {
                            spacing: 0
                            Layout.fillWidth: true
                            Text { text: net.name; font.family: Theme.fontUi; font.pixelSize: Theme.sizeBody; font.weight: Font.DemiBold; color: Theme.text; elide: Text.ElideRight; Layout.fillWidth: true }
                            Text { visible: text !== ""; text: net.detail; font.family: Theme.fontUi; font.pixelSize: Theme.sizeSmall; color: Theme.textMuted }
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.minimumHeight: Theme.sizeLarge
                        color: "transparent"
                        visible: net.detail !== ""
                        Accessible.role: Accessible.Button
                        Accessible.name: qsTr("Devices on this network")
                        RowLayout {
                            anchors { fill: parent; leftMargin: Theme.space * 2; rightMargin: Theme.space * 2 }
                            spacing: Theme.space * 2
                            Text { Layout.fillWidth: true; text: qsTr("Devices on this network"); font.family: Theme.fontUi; font.pixelSize: Theme.sizeBody; color: Theme.text }
                            Text {
                                text: cc.scanState === "busy" ? qsTr("Searching") : cc.scanState === "done" ? cc.scanResult.length : ""
                                font.family: Theme.fontUi; font.pixelSize: Theme.sizeSmall; font.features: { "tnum": 1 };
                                color: Theme.textMuted
                            }
                            Image { source: Qt.resolvedUrl("../icons/16/chevron.svg"); sourceSize: Qt.size(16, 16); rotation: cc.scanState === "done" ? 90 : 0 }
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (cc.scanState === "busy") return;
                                if (cc.scanState === "done") { cc.scanState = ""; return; }
                                cc.scanState = "busy"; scan.running = true;
                            }
                        }
                    }
                    Text {
                        visible: cc.scanState === "error"
                        Layout.fillWidth: true
                        Layout.leftMargin: Theme.space * 2; Layout.rightMargin: Theme.space * 2; Layout.bottomMargin: Theme.space
                        text: scanErr.text.trim() || qsTr("Search failed")
                        wrapMode: Text.Wrap
                        font.family: Theme.fontUi; font.pixelSize: Theme.sizeSmall; color: Theme.textMuted
                    }
                    Repeater {
                        model: cc.scanState === "done" ? cc.scanResult : []
                        delegate: ColumnLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.leftMargin: Theme.space * 2; Layout.rightMargin: Theme.space * 2; Layout.bottomMargin: Theme.space
                            spacing: 0
                            Text { text: modelData[1] || modelData[0]; font.family: Theme.fontUi; font.pixelSize: Theme.sizeBody; color: Theme.text; elide: Text.ElideRight; Layout.fillWidth: true }
                            Text { visible: !!modelData[1]; text: modelData[0]; font.family: Theme.fontMono; font.pixelSize: Theme.sizeSmall; color: Theme.textMuted }
                        }
                    }
                }
            }

            // Volume and brightness
            Rectangle {
                Layout.fillWidth: true
                visible: cc.sink !== null || light.present
                implicitHeight: sliders.implicitHeight + Theme.space * 4
                radius: Theme.radiusRow
                color: Theme.surfaceRaised
                ColumnLayout {
                    id: sliders
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.space * 2 }
                    spacing: Theme.space * 2
                    LevelSlider {
                        visible: cc.sink !== null && cc.sink.audio !== null
                        Layout.fillWidth: true
                        iconName: "volume"; label: qsTr("Volume")
                        value: cc.sink && cc.sink.audio ? (cc.sink.audio.muted ? 0 : cc.sink.audio.volume) : 0
                        onMoved: v => { if (!cc.sink || !cc.sink.audio) return; cc.sink.audio.muted = false; cc.sink.audio.volume = v; }
                    }
                    LevelSlider {
                        visible: light.present
                        Layout.fillWidth: true
                        iconName: "brightness"; label: qsTr("Brightness")
                        value: light.value
                        onMoved: v => light.set(v)
                    }
                }
            }

            Text {
                visible: cc.hasBattery
                Layout.leftMargin: Theme.space * 2
                Layout.bottomMargin: Theme.space
                text: {
                    if (!cc.hasBattery) return "";
                    const first = qsTr("Battery %1 %").arg(cc.batteryPercent);
                    const secs = cc.battery.timeToEmpty;
                    if (cc.battery.state === UPowerDeviceState.Charging) return first + "\n" + qsTr("Charging");
                    if (secs > 0) return first + "\n" + qsTr("about %1 h left").arg(Math.max(1, Math.round(secs / 3600)));
                    return first;
                }
                font.family: Theme.fontUi; font.pixelSize: Theme.sizeSmall; color: Theme.textMuted
            }
        }
    }
}
