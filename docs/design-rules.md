# Design rules

Binding for the shell, every module, the theme and the Android Mirror app. Values live in `theme/tokens/tokens.json`. Colours follow the design token sheet (warm greys, brass accent, D20).

**Copy nothing.** No elements, icons, wallpapers, window buttons, dock or menu-bar layouts from macOS, Windows, LunariaOS or NotchPixel. No Apple fonts, no third-party product names ("Dynamic Island", "Liquid Glass", "Finder", "PC Deck"). No hanging notch, no icon row as navigation, no wavy progress bar.

## Base (1–10)

1. **Type:** Inter for UI, JetBrains Mono for code/terminal. Max 3 sizes per surface (12/14/20 px). Tabular figures in bar and stats. Tracking follows Inter's dynamic metrics (20 px: −0.33 px, token `trackingTitle`); sizes from 32 px up use the Inter Display cut. The same font and rendering (grayscale antialiasing, slight hinting) apply to every app, not only the shell (D21).
2. **Grid:** all spacing in steps of 8 px.
3. **Corners:** 24 px for windows, popups and cards; everything inside follows rule 24. Fully rounded (capsule) only for free-standing controls: bar islands, capsule, dock, tooltips, chips, switches, round icon buttons.
4. **Color:** one dark and one light palette in warm greys (dark ground #131312, text #EDEBE6; light ground #EDEDE9, text #161614), exactly ONE accent color: brass by default (#D4B27A dark / #856629 light). Status colours (warning, danger) are not accents and appear only when something needs action (rule 21).
5. **Material:** the glass material (see rule 22) only on bar, launcher, popups and the capsule. Working windows stay opaque.
6. **Restraint:** no borders where spacing works; no shadow overkill. *(Changed by rule 20: the former "no icons where text is clearer" now applies only to content, not to buttons.)*
7. **Icons:** one consistent line-icon family (Phosphor/Lucide style) on a 16 px grid, visible stroke always 1.6 px (16 px icon: 1.6; 20 px dock icon: 1.28; 24 px: 1.07 in a 16 viewBox), accent color for the active state.
8. **Windows:** no classic title-bar buttons; actions via context menu / gestures.
9. **Motion:** two curves. **Keim** `cubic-bezier(0.16, 1, 0.3, 1)` for opening, showing and moving, 150/200/250 ms; elements grow out of their trigger. **Rückzug** `cubic-bezier(0.7, 0, 0.84, 0)` for closing and hiding, 100–150 ms: leaving is faster than arriving. Tokens `motion.easing` / `motion.easingExit` (D19).
10. **Eco mode:** same UI without blur, glass, shadows, animation – must still look premium.

## Activity Capsule (11–16)

11. Floats with a gap to the top edge; closed it is a compact pill: status signal left, one word or number right.
12. Opening: the same surface first grows wider, then taller. No new window.
13. Module switching by text chips (short module names) or swipe – no icon row.
14. Nested radii: outer 24 px, tiles 16 px, buttons capsule.
15. Content may tint the capsule (album color) only as an accent: edge light or progress bar, never full fill.
16. Exactly one primary action per module, in the accent color.

## Language (17–19)

17. All UI text is English by default.
18. Translatable layout: no text in images or icons; labels, chips, buttons and capsule tolerate ~30 % longer words (German stress test); locale-aware date/time/number placeholders; mirrorable for RTL.
19. Control center has a "Language" row with a hint that more languages come as language packs.

## Minimal (20–25)

20. **No labels under or next to buttons.** A button is an icon. Its name appears as a tooltip after 500 ms hover / long press and is always set as the accessible name (screen readers). Text stays only where it *is* the content: titles, values, file names, messages, settings rows.
21. **Debloat:** one app per job, nothing preinstalled that is not used daily; no welcome tours, no tip popups, no badges unless something needs action. Every screen must pass the test "can I remove one more element?".
22. **Liquid glass, sparingly:** the glass material is a refraction lens (ported from liquidGL) on at most 3 surfaces visible at once: bar, capsule and one open popup (launcher *or* control center). The dock counts as the third surface while no popup is open: it is glass at rest and turns opaque (150 ms) as soon as any popup opens (launcher, control center, window list, context menu), so never more than 3 lenses are visible. Never on windows, lists, cards or buttons inside a surface. Real liquid glass, not frosted blur: the backdrop is displaced in a 10 px rim zone (strength 36, soft 4 px, centre clear); blur only 3 px for readability; saturation 150 %; fill .44 dark / .56 light; 1 px light edge (.16), rim glow (.06, 14 px), grain 3 %. No animated specular. Where a window lies under a surface, the shell cannot refract it: the surface keeps fill and edges and the compositor blurs behind it (see docs/components.md). Off (opaque #222220 / #FFFFFF) in Eco mode and on battery < 20 %.
23. **Curated customization:** user options only change token values the design already defines (light/dark/auto, one of 6 tested accents, 3 scale steps, wallpaper, Eco). Dock: on/off, autohide on/off (default on), hover magnification on/off (default off; only the icon under the pointer grows to 125 %, neighbours stay still, off in Eco and with reduced motion). No dock position or size. No icon themes, layouts, radii, spacing or font choices in Settings. See [requirements.md](requirements.md#customization-vs-minimalism-resolved-2026-12-03).
24. **Concentric radii:** when an element sits closer to a corner than that corner's radius, its radius is the outer radius minus the gap (24 → 16 → 8 at an 8 px gap). Rows, fields, menu items, tiles and toggles inside a 24 px surface are 16 px; icon tiles and buttons inside those rows are 8 px. Inside a capsule only circles or capsules sit, with the same gap on every side (dock: 12 px, bar islands: 8 px). Owner decision 2026-12-04: one consistent, clean shape language.
25. **No dot chains:** UI text never strings facts together with a middle dot or bullet ("Wi-Fi · 5 GHz · secure"). Extra information goes into a second line (12 px, Text 2). Applies to capsule texts, control-center subtitles (Wi-Fi, battery), settings rows, search-result paths, vault rows and inspect facts. Content shown by apps or web pages is out of scope. Checked in CI by `scripts/ui-strings.py --check`. Owner decision 2026-12-04 (D19).
26. **No grey text on overlay glass:** on glass in overlay state (popups: launcher, control center, prompt, Windows apps, dock lists; any surface with a window under it) secondary text uses the primary text colour, because Text 2 over a bright window behind the 0.44 dark fill drops to about 1.2:1. Hierarchy there comes from size (12 vs 14 px) and weight, not colour. Over the wallpaper (refract state), on opaque surfaces and on the lock and login screens Text 2 stays. Owner decision 2026-12-08 (D24).
