// Waiting rule (Bausteine): nothing for the first 300 ms; then visible for at least 500 ms so it
// never blinks. Bind `busy`; read `showing`.
import QtQuick
import "."

QtObject {
    id: root
    property bool busy: false
    property bool showing: false
    property double shownAt: 0

    onBusyChanged: {
        if (busy) { hideLater.stop(); if (!showing) showLater.restart(); }
        else {
            showLater.stop();
            if (showing) {
                const left = Theme.behaviorSpinnerMinMs - (Date.now() - shownAt);
                if (left > 0) { hideLater.interval = left; hideLater.restart(); } else showing = false;
            }
        }
    }
    property Timer showLater: Timer { interval: Theme.behaviorSpinnerDelayMs; onTriggered: { root.showing = true; root.shownAt = Date.now(); } }
    property Timer hideLater: Timer { onTriggered: root.showing = false }
}
