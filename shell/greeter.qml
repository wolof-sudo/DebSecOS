// DebSecOS login screen (greetd greeter). Runs as the _greetd user inside a small Hyprland
// (/usr/share/debsecos/greeter/hyprland.conf, started by debsecos-greeter) and looks like the
// lock screen (AuthView): same card, same field, same power buttons.
// Flow: createSession(user) → greetd asks for the password (PAM) → respond → readyToLaunch →
// launch debsecos-session → Quickshell exits, Hyprland exits, greetd starts the session.
//   quickshell ipc --any-display -p /usr/share/debsecos/shell/greeter.qml call greeter state
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Greetd
import "components"
import "modules"

ShellRoot {
    id: root
    // same interface as LockScreen, so AuthView works with both
    property string password: ""
    property bool checking: false
    property string message: ""
    property int failures: 0
    property int shakes: 0
    property bool responded: false

    // People who can log in: uid 1000–59999 with a real shell (no system accounts, no nologin)
    property var users: []
    property int userIndex: 0
    readonly property string userName: users.length > 0 ? users[userIndex] : ""

    FileView {
        path: "/etc/passwd"
        blockLoading: true
        onLoaded: {
            const list = [];
            for (const line of text().split("\n")) {
                const f = line.split(":");
                const uid = parseInt(f[2]);
                if (f.length < 7 || uid < 1000 || uid >= 60000) continue;
                if (/(nologin|false)$/.test(f[6])) continue;
                list.push(f[0]);
            }
            root.users = list;
            root.pickUser();
        }
    }
    function pickUser() {
        const i = users.indexOf(lastUser.loaded ? lastUser.text().trim() : "");
        userIndex = i >= 0 ? i : 0;
    }
    Component.onCompleted: pickUser()
    // The account that logged in last comes first next time (directory from debsecos-session)
    FileView {
        id: lastUser
        path: "/var/cache/debsecos-greeter/last-user"
        blockLoading: true
        blockWrites: true            // written right before Quickshell exits
        printErrors: false
        onLoaded: root.pickUser()
    }

    function submit() {
        if (checking || password === "" || userName === "") return;
        if (!Greetd.available) { message = qsTr("Login is not available right now"); return; }
        checking = true; responded = false; message = "";
        Greetd.createSession(userName);
    }
    function failed(text) {
        checking = false;
        password = "";
        failures += 1;
        shakes += 1;
        message = text;
    }

    Connections {
        target: Greetd
        function onAuthMessage(text, error, responseRequired, echoResponse) {
            if (responseRequired) {
                // One answer per attempt: a second question (expired password, 2FA) is not
                // handled here; cancel instead of sending the password again.
                if (root.responded) { Greetd.cancelSession(); root.failed(qsTr("This account needs a step the login screen cannot do yet")); return; }
                root.responded = true;
                Greetd.respond(root.password);
            } else if (error) {
                root.message = text;
            }
        }
        // After a wrong password Quickshell cancels the greetd session and greetd answers that with
        // an error too (boot test: one wrong password counted twice). Only the first one counts.
        function onAuthFailure(text) { if (root.checking) root.failed(qsTr("Wrong password")); }
        function onError(text) { if (root.checking) root.failed(text !== "" ? text : qsTr("Login failed")); }
        function onReadyToLaunch() {
            root.password = "";
            lastUser.setText(root.userName + "\n");
            Greetd.launch(["debsecos-session"], ["XDG_SESSION_TYPE=wayland", "XDG_SESSION_DESKTOP=DebSecOS", "XDG_CURRENT_DESKTOP=Hyprland"]);
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            readonly property bool primary: modelData === Quickshell.screens[0]
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: Theme.bg
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "debsecos-greeter"
            WlrLayershell.keyboardFocus: primary ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            AuthView {
                anchors.fill: parent
                ctx: root
                showCard: win.primary
                userName: root.userName
                canSwitchUser: root.users.length > 1
                submitLabel: qsTr("Log in")
                onSwitchUser: { root.userIndex = (root.userIndex + 1) % root.users.length; root.password = ""; root.message = ""; }
            }
        }
    }

    // For the boot test and helpers
    IpcHandler {
        target: "greeter"
        function state(): string { return GreetdState.toString(Greetd.state); }
        function user(): string { return root.userName; }
        function failures(): int { return root.failures; }
        function available(): bool { return Greetd.available; }
    }
}
