# Components ("Bausteine")

One component set for shell and Android. Values live in `theme/tokens/tokens.json` (groups `size`,
`behavior`, `glass`, `radius`) and reach QML (`Theme.*`), Hyprland and Android (`res/values/tokens.xml`,
generated, CI checks it is in sync). Design: canvas v42, board "Bausteine"; full table in
project files `DebSecOS/bausteine-tokens.md`. Rules 1–24 apply (rule 24 = concentric radii).

## Height ladder

Only five heights: **24** inline · **32** compact · **40** standard · **48** large · **56** rich
(`Theme.sizeInline … sizeRich`). Click area never below 40 (`behaviorHitMin`), touch 48.

| Component | QML | Size |
|---|---|---|
| Icon button | `IconButton` | 40 circle, icon 16; `size: Theme.sizeInline` in the bar (click area stays 40); `primary` = 48 accent circle; `inRow` = 32, radius 8 |
| Text button | `TextButton` | 40 capsule (decisions and irreversible actions keep words) |
| Switch | `Toggle` | 40 × 24 capsule, knob 16, gap 4, click area 40 |
| Segment choice (also replaces tabs) | `Segmented` | 40 capsule, options capsules 4 px inside |
| Tooltip | `Tip` | 32 capsule, inside 16, opaque `Theme.tooltip`, text 12 |
| Menu row / list row / rich row | Dock menu, window list, launcher | 40 / 48 / 56, radius 16, inside 16 (rich: 8/16, icon tile 40 radius 8) |
| Search field | Launcher | 56, radius 16, inside 24, text 20 |
| Popup | Launcher, prompt, Windows apps, dock popups | radius 24, inside 8, Linse |

## Behaviour

- **Tooltip chain** (`TooltipChain`): first tooltip after 500 ms; moving to a neighbour within 300 ms opens it at once. Keyboard focus and errors show immediately.
- **Waiting** (`DelayedBusy`): nothing for 300 ms, then shown for at least 500 ms. Used by the busy pill ("Preparing …").
- **Undo instead of asking**: `prompt.toast` IPC shows a 6 s toast with Undo. Remove metadata (`debsecos-scrub`, Thunar action) keeps the originals until the toast ends. Thunar's trash needs no question either (Ctrl+Z / restore). Only irreversible actions ask, with the action named on the button.
- Owner decided 2026-12-04 (D19): exit curve "Rückzug" for closing and hiding (rule 9: Capsule close, Dock hide, window list, tooltip out, Hyprland windowsOut/layersOut/fadeOut), and no middle-dot chains in UI strings (rule 25, `scripts/ui-strings.py --check` in CI).

## Linse (liquid glass)

`shell/components/LiquidGlass.qml` + `shell/shaders/liquidglass.frag` (Android: `LiquidGlass.kt`, AGSL, Android 13+).
Three states, chosen per surface and frame:

| State | When | What you see |
|---|---|---|
| **refract** | only wallpaper under the surface | the wallpaper is *displaced* at the rim (10 px zone, strength 36 → max 18 px, soft 4 px, centre clear), 3 px blur, saturation 150 %, fill, light edge, rim glow, grain |
| **overlay** | a window lies under the surface (`Occlusion` via Hyprland IPC), and always for popups | fill + light edge + rim glow + grain with alpha; Hyprland blurs the window behind (3 px, layer rules in `hyprland.conf`) |
| **opaque** | Eco, battery < 20 %, dock while a popup is open (rule 22) | `#222220` / `#FFFFFF` |

Honest limit: a Wayland layer-shell client (the shell) cannot read other applications' pixels, so it
can only refract the wallpaper. Real refraction of windows would need a Hyprland plugin that runs the
shader inside the compositor. That is possible but not built; until then glass over windows is fill +
edges + compositor blur, not displacement.

Who uses it: bar, capsule, dock (refract or overlay), launcher, prompt, Windows apps page, dock window
list and menu (overlay). No `MultiEffect` blur anywhere in the shell.

Not tested: the shader on a GPU (it compiles with `qsb` for GLSL/HLSL/MSL), the AGSL on a device,
`Occlusion` against a live Hyprland, the layer-rule syntax (Hyprland moved to a Lua config in newer
releases; ours is hyprlang syntax for the trixie-backports version), performance (design estimate
0.3–1 ms per frame for 3 surfaces on an iGPU, not measured).
