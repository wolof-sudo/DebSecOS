// The taskbar state signal (design 30a): a ring around the app button.
//   windows 0           → no ring
//   windows 1           → one arc with an 18 % gap, rotated -58°
//   windows n (2..4)    → n arcs with 10 % gaps
//   urgent              → ring in accent + 8 px dot at the arc end
//   launching           → 30 % accent arc on a faint track (no spinning)
import QtQuick
import "."

Canvas {
    id: ring
    property int windows: 0
    property bool active: false
    property bool urgent: false
    property bool launching: false
    property color ringColor: active ? Theme.text : Theme.textMuted
    // animated so arcs morph when windows are added or removed (200 ms)
    property real arcs: Math.min(windows, Theme.taskbarMaxArcs)
    Behavior on arcs { enabled: !Settings.eco; NumberAnimation { duration: Theme.taskbarDurOpen; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easing } }

    implicitWidth: Theme.taskbarSlot
    implicitHeight: Theme.taskbarSlot
    renderStrategy: Canvas.Cooperative
    onArcsChanged: requestPaint()
    onUrgentChanged: requestPaint()
    onLaunchingChanged: requestPaint()
    onRingColorChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const c = width / 2, r = Theme.taskbarRingRadius, lw = Theme.taskbarRingWidth;
        const rot = Theme.taskbarRingRotation * Math.PI / 180;
        ctx.lineWidth = lw;
        ctx.lineCap = "round";

        if (launching) {
            ctx.strokeStyle = Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, Theme.taskbarTrackAlpha);
            ctx.beginPath(); ctx.arc(c, c, r, 0, 2 * Math.PI); ctx.stroke();
            ctx.strokeStyle = Theme.accent;
            ctx.beginPath(); ctx.arc(c, c, r, rot, rot + 2 * Math.PI * Theme.taskbarLaunchArc); ctx.stroke();
            return;
        }
        if (arcs <= 0.01) return;

        const n = Math.max(1, Math.round(arcs));
        const gap = n === 1 ? Theme.taskbarGapOpen : Theme.taskbarGapMulti;
        const seg = 2 * Math.PI / n;
        const sweep = seg * (1 - gap) * Math.min(1, arcs);   // grows in while morphing from 0
        ctx.strokeStyle = urgent ? Theme.accent : ringColor;
        let end = rot;
        for (let i = 0; i < n; i++) {
            const start = rot + i * seg;
            end = start + sweep;
            ctx.beginPath(); ctx.arc(c, c, r, start, end); ctx.stroke();
        }
        if (urgent) {
            const d = Theme.taskbarUrgentDot / 2;
            const x = c + r * Math.cos(end), y = c + r * Math.sin(end);
            ctx.fillStyle = Theme.surface;               // 2 px rim in bar colour
            ctx.beginPath(); ctx.arc(x, y, d + 2, 0, 2 * Math.PI); ctx.fill();
            ctx.fillStyle = Theme.accent;
            ctx.beginPath(); ctx.arc(x, y, d, 0, 2 * Math.PI); ctx.fill();
        }
    }
}
