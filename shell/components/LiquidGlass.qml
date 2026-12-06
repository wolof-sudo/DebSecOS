// Linse – the one glass material (rule 22, Bausteine canvas v42). Three states:
//  refract  – nothing between surface and wallpaper: the shader displaces the wallpaper at the
//             rim (real liquid glass), 3 px readability blur, saturation, fill, light edge, grain
//  overlay  – a window lies under the surface: same fill/edge/grain drawn with alpha, Hyprland's
//             layer blur supplies the backdrop. Refraction of window pixels is not possible from
//             the shell (layer-shell clients cannot sample other clients); this is the honest limit.
//  opaque   – Eco, battery < 20 %, dock while a popup is open, or no wallpaper: flat #222220/#FFFFFF
import QtQuick
import "."

Item {
    id: root
    property real radius: Theme.radiusCapsuleOuter
    property Item wallpaper            // Image of the current wallpaper, sized to the screen
    property var screen: null          // ShellScreen of the owning window (for occlusion)
    // Position of this surface on the screen. Layer-shell windows do not know their global
    // position, so the owner computes it from its anchors and margins.
    property point screenPos: Qt.point(0, 0)
    property bool eco: Settings.eco
    property bool forceOverlay: false  // popups over windows: skip the wallpaper path
    readonly property bool allowed: !eco && Settings.glassAllowed
    readonly property bool covered: forceOverlay || wallpaper === null
        || Occlusion.covers(screen, Qt.rect(screenPos.x, screenPos.y, width, height), Occlusion.revision)
    readonly property string state_: !allowed ? "opaque" : covered ? "overlay" : "refract"

    Rectangle {
        anchors.fill: parent
        visible: root.state_ === "opaque"
        radius: root.radius
        color: Theme.glassOpaque
        border.width: 1
        border.color: Theme.line
    }

    // Overlay without a wallpaper texture (popups, lock screen): plain fill and light edge. There
    // is nothing to refract, so the shader would only cost a render pass.
    readonly property bool flat: root.state_ === "overlay" && (root.forceOverlay || root.wallpaper === null)
    Rectangle {
        anchors.fill: parent
        visible: root.flat
        radius: root.radius
        color: Qt.rgba(Theme.glassTint.r, Theme.glassTint.g, Theme.glassTint.b, Theme.glassFillAlpha)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, Theme.glassHighlight / 2)
    }

    // Own copy of the wallpaper: a Qt Quick item can only be drawn in one window, and every
    // glass surface lives in its own layer-shell window (found in the demo VM: "Cannot use
    // same item on different windows"). Image is a texture provider, so it stays hidden.
    Image {
        id: wallpaperCopy
        visible: false
        source: root.wallpaper && !root.forceOverlay ? root.wallpaper.source : ""
        width: root.wallpaper ? root.wallpaper.width : 1
        height: root.wallpaper ? root.wallpaper.height : 1
        // Half resolution: the shader blurs (3 px) and displaces this copy anyway; one copy per
        // glass window (scripts/shell-ram.sh)
        sourceSize: Qt.size(Math.ceil(width / 2), Math.ceil(height / 2))
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
    }

    ShaderEffect {
        anchors.fill: parent
        visible: root.state_ !== "opaque" && !root.flat
        blending: root.state_ === "overlay"
        property variant source: wallpaperCopy
        readonly property point origin: root.screenPos
        property vector4d bounds: root.wallpaper
            ? Qt.vector4d(origin.x / root.wallpaper.width, origin.y / root.wallpaper.height,
                          root.width / root.wallpaper.width, root.height / root.wallpaper.height)
            : Qt.vector4d(0, 0, 1, 1)
        property vector4d fill: Qt.vector4d(Theme.glassTint.r, Theme.glassTint.g, Theme.glassTint.b, Theme.glassFillAlpha)
        property size boxSize: Qt.size(root.width, root.height)
        property size texSize: root.wallpaper ? Qt.size(root.wallpaper.width, root.wallpaper.height) : Qt.size(1, 1)
        property real radius: Math.min(root.radius, Math.min(root.width, root.height) / 2)
        property real edgePx: Theme.glassEdgePx
        property real softPx: Theme.glassEdgeSoftPx
        property real strengthPx: Theme.glassStrengthPx
        property real blurPx: Theme.glassBlurPx
        property real saturation: Theme.glassSaturation
        property real highlight: Theme.glassHighlight
        property real glow: Theme.glassRimGlow
        property real glowPx: Theme.glassRimGlowPx
        property real grain: Theme.glassGrain
        property real mode: root.state_ === "overlay" ? 1 : 0
        fragmentShader: Qt.resolvedUrl("../shaders/liquidglass.frag.qsb")
    }
}
