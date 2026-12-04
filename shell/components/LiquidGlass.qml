// Glass surface. Refracts the wallpaper (the only layer the shell can sample;
// windows behind a layer surface are composited by Hyprland and are not visible here).
// Falls back to a flat tinted surface in Eco mode or when the shader is missing.
import QtQuick
import "."

Item {
    id: root
    property real radius: Theme.radiusCapsuleOuter
    property Item wallpaper            // Image of the current wallpaper, sized to the screen
    // Position of this surface on the screen. Layer-shell windows do not know their global
    // position, so the owner computes it from its anchors and margins.
    property point screenPos: Qt.point(0, 0)
    property bool eco: Settings.eco
    readonly property bool glass: !eco && wallpaper !== null && Settings.glassAllowed

    Rectangle {
        anchors.fill: parent
        visible: !root.glass
        radius: root.radius
        color: Theme.surface
        border.width: 1
        border.color: Theme.line
    }

    ShaderEffect {
        anchors.fill: parent
        visible: root.glass
        property variant source: ShaderEffectSource {
            sourceItem: root.wallpaper
            hideSource: false
            live: false              // wallpaper is static: render once, not every frame
        }
        readonly property point origin: root.screenPos
        property vector4d bounds: root.wallpaper
            ? Qt.vector4d(origin.x / root.wallpaper.width, origin.y / root.wallpaper.height,
                          root.width / root.wallpaper.width, root.height / root.wallpaper.height)
            : Qt.vector4d(0, 0, 1, 1)
        property size boxSize: Qt.size(root.width, root.height)
        property size texSize: root.wallpaper ? Qt.size(root.wallpaper.width, root.wallpaper.height) : Qt.size(1, 1)
        property real radius: Math.min(root.radius, Math.min(root.width, root.height) / 2)
        property real refraction: Theme.glassRefraction
        property real bevelDepth: Theme.glassBevelDepth
        property real bevelWidth: Theme.glassBevelWidth
        property real frost: Theme.glassFrost
        property vector4d tint: Qt.vector4d(Theme.glassTint.r, Theme.glassTint.g, Theme.glassTint.b, Theme.glassTintAlpha)
        fragmentShader: Qt.resolvedUrl("../shaders/liquidglass.frag.qsb")
    }
}
