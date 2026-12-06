// Lock screen (design screen "Sperre"): ext-session-lock via Quickshell, password checked by PAM.
// Locks on Super+L, after 5 min without input, on `loginctl lock-session` and before sleep.
// The compositor keeps the screen covered until the lock says so: if the shell dies while locked,
// Hyprland shows a solid colour, never the desktop (allow_session_lock_restore lets a restarted
// shell take the lock back).
//   quickshell ipc -p /usr/share/debsecos/shell call lock lock
//   quickshell ipc -p /usr/share/debsecos/shell call lock state      → unlocked | locked | secure
//   quickshell ipc -p /usr/share/debsecos/shell call lock failures   → wrong passwords since locking
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pam
import "../components"

Scope {
    id: root
    property string password: ""          // shared by the surfaces of all screens
    property bool checking: false
    property string message: ""           // shown under the field: wrong password, PAM errors
    property int failures: 0
    property int shakes: 0                // surfaces shake the card when this changes
    property bool liveSystem: false       // live ISO: no idle lock (the user does not know the password)
    property bool sleeping: false
    property bool responded: false
    readonly property bool locked: sessionLock.locked

    function lock() {
        if (sessionLock.locked) return;
        password = ""; message = ""; failures = 0;
        sessionLock.locked = true;
    }

    function submit() {
        if (checking || password === "") return;
        checking = true; responded = false; message = "";
        if (!pam.start()) { checking = false; message = qsTr("Password check is not available"); }
    }

    WlSessionLock {
        id: sessionLock
        // Sleep waits (logind delay inhibitor) until every screen is covered
        onSecureChanged: if (secure && root.sleeping) root.holdSleep = false
        LockSurface { ctx: root }
    }

    PamContext {
        id: pam
        configDirectory: "../pam"          // shell/pam, root-owned, ships with the package
        config: "debsecos-lock"
        onPamMessage: {
            if (responseRequired) {
                // One answer per attempt: a second question (e.g. expired password) is not handled
                // here; abort instead of sending the password again.
                if (root.responded) { abort(); return; }
                root.responded = true;
                respond(root.password);
            } else if (messageIsError) {
                root.message = message;
            }
        }
        onCompleted: result => {
            root.checking = false;
            root.password = "";
            if (result === PamResult.Success) {
                root.message = "";
                sessionLock.locked = false;
                return;
            }
            root.failures += 1;
            root.shakes += 1;
            if (result === PamResult.MaxTries) root.message = qsTr("Too many attempts. Wait a moment.");
            else if (result === PamResult.Error && root.message !== "") return;
            else root.message = qsTr("Wrong password");
        }
    }

    // Idle: lock after 5 minutes; once locked, the screens go dark after one more minute.
    // Video players and calls hold an idle inhibitor, so they keep the screen on.
    IdleMonitor {
        enabled: !root.liveSystem && !sessionLock.locked
        timeout: 300
        onIsIdleChanged: if (isIdle) root.lock()
    }
    IdleMonitor {
        enabled: sessionLock.locked
        timeout: 60
        onIsIdleChanged: Hyprland.dispatch(isIdle ? "dpms off" : "dpms on")
    }

    GlobalShortcut { name: "lock"; onPressed: root.lock() }

    IpcHandler {
        target: "lock"
        function lock(): void { root.lock(); }
        function state(): string { return sessionLock.secure ? "secure" : sessionLock.locked ? "locked" : "unlocked"; }
        function failures(): int { return root.failures; }
    }

    Process {
        running: true
        command: ["grep", "-qw", "boot=live", "/proc/cmdline"]
        onExited: code => root.liveSystem = code === 0
    }

    // logind: lock before sleep and on `loginctl lock-session`. gdbus is a small C client; the
    // shell has no D-Bus API of its own for system signals.
    readonly property string sessionPath: {
        const id = Quickshell.env("XDG_SESSION_ID") || "";
        let out = "";
        for (let i = 0; i < id.length; i++) {
            const c = id[i];
            out += /[A-Za-z0-9]/.test(c) && !(i === 0 && /[0-9]/.test(c)) ? c : "_" + c.charCodeAt(0).toString(16).padStart(2, "0");
        }
        return out === "" ? "" : "/org/freedesktop/login1/session/" + out;
    }
    Process {
        running: true
        command: ["gdbus", "monitor", "--system", "--dest", "org.freedesktop.login1"]
        stdout: SplitParser {
            onRead: line => {
                if (line.includes("org.freedesktop.login1.Manager.PrepareForSleep (true")) {
                    root.sleeping = true;
                    root.lock();
                    if (sessionLock.secure) root.holdSleep = false;
                } else if (line.includes("org.freedesktop.login1.Manager.PrepareForSleep (false")) {
                    root.sleeping = false;
                    root.holdSleep = true;
                } else if (line.includes("org.freedesktop.login1.Session.Lock ()")
                           && (root.sessionPath === "" || line.startsWith(root.sessionPath + ":"))) {
                    root.lock();
                }
            }
        }
    }

    // Delay inhibitor: logind waits (max. 5 s) before sleeping until this process ends, so the
    // lock is on screen before the machine sleeps and nothing shows on wake.
    property bool holdSleep: true
    Process {
        running: root.holdSleep
        stdinEnabled: true
        command: ["systemd-inhibit", "--what=sleep", "--mode=delay", "--who=DebSecOS",
                  "--why=Lock the screen before sleep", "sh", "-c", "read _"]
    }
}
