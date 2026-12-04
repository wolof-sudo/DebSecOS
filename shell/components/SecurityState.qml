// Security state for the shell: the four lights, reboot hint, screen sharing.
// Polls `debsecos-security --json` once a minute (cheap shell script, no daemon).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

Singleton {
    id: root
    property string encrypted: "unknown"
    property string updates: "unknown"
    property string firewall: "unknown"
    property string secureboot: "unknown"
    property bool rebootRequired: false
    property bool firstbootDiskguard: false

    // Screen sharing: any running video capture stream (portal screencast) → visible indicator.
    // Matches PipeWire nodes with media.class "Video/Source" that are streams. To verify on
    // real hardware with xdg-desktop-portal-hyprland (docs/security.md).
    readonly property bool screenShared: Pipewire.nodes.values.some(n => n.isStream && n.properties["media.class"] === "Video/Source")
    PwObjectTracker { objects: Pipewire.nodes.values }

    function refresh() { status.running = true; }

    Process {
        id: status
        command: ["debsecos-security", "status", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const s = JSON.parse(text);
                    root.encrypted = s.encrypted; root.updates = s.updates;
                    root.firewall = s.firewall; root.secureboot = s.secureboot;
                    root.rebootRequired = s.reboot_required;
                } catch (e) { /* keep last state */ }
            }
        }
    }
    Timer { interval: 60000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.refresh() }

    FileView {
        path: "/var/lib/debsecos/firstboot-diskguard"
        onLoaded: root.firstbootDiskguard = true
        onLoadFailed: root.firstbootDiskguard = false
    }
}
