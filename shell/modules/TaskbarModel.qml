// Groups the open windows of one screen by app and merges them with the pins.
// Result `groups`: [{ id, entry, pinned, windows: [Toplevel], active, urgent, launching }]
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../components"

QtObject {
    id: model
    property var screen
    property var urgentWindows: ({})     // Toplevel → true, set from Hyprland "urgent" events
    property var launching: ({})         // desktop id → true while starting (max 10 s)
    property var failed: ({})            // desktop id → true when no window came within 10 s

    function keyFor(toplevel) {
        const e = DesktopEntries.heuristicLookup(toplevel.appId);
        return e ? e.id : toplevel.appId;
    }

    function onThisScreen(t) {
        return !model.screen || t.screens.length === 0 || t.screens.some(s => s.name === model.screen.name);
    }

    readonly property var groups: {
        const tops = ToplevelManager.toplevels.values;
        const byKey = {};
        const order = [];
        for (const t of tops) {
            if (!onThisScreen(t)) continue;
            const k = keyFor(t);
            if (!byKey[k]) { byKey[k] = []; order.push(k); }
            byKey[k].push(t);
        }
        const make = (id, pinned) => {
            const wins = byKey[id] || [];
            return {
                id: id,
                entry: DesktopEntries.byId(id) || DesktopEntries.heuristicLookup(id),
                pinned: pinned,
                windows: wins,
                active: wins.some(w => w.activated),
                urgent: wins.some(w => model.urgentWindows[w] === true),
                launching: model.launching[id] === true && wins.length === 0,
                failed: model.failed[id] === true && wins.length === 0
            };
        };
        const pinned = Settings.pins.map(id => make(id, true));
        const others = order.filter(k => !Settings.pins.includes(k)).map(k => make(k, false));
        return { pinned: pinned, others: others, all: pinned.concat(others) };
    }

    function launch(group) {
        if (!group.entry) return;
        group.entry.execute();
        if (failed[group.id]) { const f = Object.assign({}, failed); delete f[group.id]; failed = f; }
        const l = Object.assign({}, launching); l[group.id] = true; launching = l;
        launchTimer.restart();
    }

    function newWindow(group) { if (group.entry) group.entry.execute(); }
    function closeAll(group) { for (const w of group.windows) w.close(); }

    // Click on an app: closed → launch; one window → focus (or minimise when already active);
    // several windows → the window list opens (handled by the button).
    function activate(group) {
        if (group.windows.length === 0) { launch(group); return; }
        const w = group.windows[0];
        if (w.activated) w.minimized = true; else w.activate();
    }

    property Timer launchTimer: Timer {
        interval: Theme.taskbarLaunchTimeoutMs
        onTriggered: {
            const f = {};
            for (const id in model.launching) {
                const g = model.groups.all.find(x => x.id === id);
                if (g && g.windows.length === 0) f[id] = true;
            }
            model.failed = f;
            model.launching = ({});
        }
    }

    property Connections hypr: Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name !== "urgent") return;
            const ht = Hyprland.toplevels.values.find(t => t.address === event.data);
            if (!ht || !ht.wayland) return;
            const u = Object.assign({}, model.urgentWindows); u[ht.wayland] = true; model.urgentWindows = u;
        }
    }
    // urgency ends when the window gets focus
    property Connections focus: Connections {
        target: ToplevelManager
        function onActiveToplevelChanged() {
            const a = ToplevelManager.activeToplevel;
            if (a && model.urgentWindows[a]) {
                const u = Object.assign({}, model.urgentWindows); delete u[a]; model.urgentWindows = u;
            }
        }
    }
}
