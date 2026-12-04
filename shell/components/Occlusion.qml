// Occlusion: is a window lying under a given screen rectangle?
// The glass shader can only refract the wallpaper (the shell cannot read other clients'
// pixels). Where a window is under a glass surface, LiquidGlass switches to overlay mode and
// Hyprland's layer blur supplies the backdrop instead. Data: Hyprland IPC (clients), refreshed
// on window events. Written against Quickshell.Hyprland; untested on a live session.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

Singleton {
    id: root
    // bumps whenever window geometry may have changed; bindings depend on it
    property int revision: 0

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            const n = event.name;
            if (["openwindow", "closewindow", "movewindow", "movewindowv2", "changefloatingmode",
                 "fullscreen", "workspace", "workspacev2", "focusedmon", "activewindowv2",
                 "minimized"].includes(n))
                refresh.restart();
        }
    }
    // coalesce bursts of events (e.g. workspace switch) into one IPC round trip
    Timer { id: refresh; interval: 50; onTriggered: { Hyprland.refreshToplevels(); root.revision++; } }
    // window resizes have no event of their own: re-check every 2 s, cheap (one IPC call)
    Timer { interval: 2000; running: true; repeat: true; onTriggered: { Hyprland.refreshToplevels(); root.revision++; } }

    // rect is in screen-local px; screen is a ShellScreen
    function covers(screen, rect, rev) {
        if (!screen) return false;
        const mon = Hyprland.monitorFor(screen);
        if (!mon || !mon.activeWorkspace) return false;
        const ws = mon.activeWorkspace.id;
        const gx = screen.x + rect.x, gy = screen.y + rect.y;
        for (const t of Hyprland.toplevels.values) {
            const o = t.lastIpcObject;
            if (!o || !o.at || !o.size || o.hidden || o.mapped === false) continue;
            if (!o.workspace || o.workspace.id !== ws) continue;
            if (o.at[0] < gx + rect.width && o.at[0] + o.size[0] > gx &&
                o.at[1] < gy + rect.height && o.at[1] + o.size[1] > gy)
                return true;
        }
        return false;
    }
}
