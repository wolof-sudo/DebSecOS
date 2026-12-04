# DebSecOS Dock – finale Werte (ersetzt Taskleisten-Insel 30a)

Stand 2026-12-04. Entscheidung Owner: Dock unten mittig, Autohide standardmässig AN. macOS nur Inspiration.
Canvas: https://claude.ai/artifact/NaefYFy7irTzGAn49pDGDK (Screens 37–40, "Dock-Check").

## Masse
- Ort: unten mittig, 8 px über dem Bildschirmrand
- Höhe: 56 px (40 Klickfläche + 2 × 8 Innenabstand), Innenabstand links/rechts 8 px
- Klickfläche 40 × 40, Knopf 32 rund, Icon 20 px (Strich 1,4)
- Abstand zwischen Icons: 8 px; angeheftet ↔ weitere offene Apps: 24 px, keine Linie
- Radius: Dock + Knöpfe 999 (Kapsel); Fensterliste, Kontextmenü 24
- Tooltip: über dem Icon, 8 px Abstand, 32 px hoch, #2E2E2B, nach 500 ms (Tastatur sofort)
- Fensterliste: 320 px breit, Zeile 48, 8 px über dem Dock, mittig am Icon; ab 8 Zeilen scrollen
- Kontextmenü: 264 px breit, Zeile 40 (New window / Unpin from dock / Close N windows)

## Zustands-Signale (Kern-Ring)
- Ring r 18,5 im 40er-Feld, Strich 2 px
- offen: Ring Text 2 (dunkel #A9A69E, hell #5A5750), Lücke 18 %
- mehrere Fenster: 2–4 Bögen, 10 % Lücke, keine Zahl
- aktiv: Knopf gefüllt Text 1 (#EDEBE6 / #161614), Icon invers, Ring Text 1
- braucht Aufmerksamkeit: Ring Akzent + Punkt 8 px mit 2 px Rand; keine Bewegung
- startet: Akzent-Bogen 30 % auf Spur 16 %, Icon 50 %, steht still
- geschlossen: Icon Text 2, kein Ring
- Fokus: 2 px Text 1, 4 px Abstand

## Autohide (Standard AN)
- Reservierter Platz: 0 px. Mit Autohide aus: 72 px (56 + 2 × 8) für Fenster gesperrt
- Griff-Linie: 64 × 4 px, Kapsel, Text 1 mit 30 %, 4 px über dem Rand; Akzent, wenn eine App Aufmerksamkeit braucht
- Annäherungszone: unterste 2 px, ganze Breite; Einblenden nach 150 ms Verweilen oder Super + T
- Ausblenden: 1 s nach Verlassen, nie solange ein Popup offen ist

## Material (Vorschlag zu Regel 22, Regel unverändert)
- In Ruhe: Linse (rgba(30,30,28,.48), blur 12, saturate 140 %, Rauschen 3 %) → Leiste + Kapsel + Dock = 3
- Sobald ein Popup offen ist: deckend #1E1E1C (150 ms) → nie mehr als 3 Linsen
- Eco: #222220, ohne Schatten/Rauschen. Hell: rgba(250,250,248,.52) bzw. deckend #FFFFFF
- Alternative: Dock immer deckend

## Bewegung (Kurve »Keim« cubic-bezier(0.16, 1, 0.3, 1))
- Einblenden: Griff-Linie breiter 64 → Dock-Breite 150 ms; ab 50 ms höher 4 → 56 px 200 ms; Icons ab 150 ms Deckkraft 0 → 1, 100 ms. Fenster bewegen sich nicht
- Ausblenden: Icons 100 ms aus, Höhe 56 → 4 (150 ms), Breite → 64 (150 ms)
- App startet: Knopf scale 0,94 150 ms; erstes Fenster → Bogen schliesst sich 250 ms; 10 s ohne Fenster → geschlossen, Tooltip "Could not start"
- Nicht angeheftete App kommt: Breite 0 → 40 px 200 ms, Icon ab 100 ms; Dock bleibt mittig
- App schliesst: Ring 150 ms aus; nicht angeheftet: Icon 150 ms aus, Breite 40 → 0 150 ms
- Fensterliste: wächst aus dem Icon nach oben, scale 0,96 → 1 + Deckkraft 200 ms, Zeilen +50 ms; zu 150 ms
- Eco: springt. Reduzierte Bewegung: nur 150 ms Deckkraft
- Hover-Vergrösserung: Standard AUS. Vorschlag: nur ein Icon 125 %, 200 ms, falls gewünscht als an/aus (Regel 23)

## Tastatur / Screenreader
- Super + T: Dock einblenden + aktives Icon fokussieren; F6 zyklisch Leiste → Kapsel → Dock
- Pfeile (RTL gespiegelt), Pos1/Ende; Enter/Leertaste; Shift+Enter neues Fenster; Shift+F10 Kontextmenü; Alt+Pfeil verschieben; Super+Alt+1…9; Esc verlässt
- SR: Symbolleiste "Dock", Gruppen "Pinned apps" / "Other open apps"; Icon z. B. "Files, 3 windows, button, 2 of 5"; "Phone needs attention" einmal höflich, auch wenn versteckt

## Einstellungen (Regel 23)
- Nur Dock an/aus, Autohide an/aus. Keine Position, keine Grösse

## Sonstiges
- Mehrere Bildschirme: eigenes Dock pro Bildschirm, angeheftete überall, offene nur wo ihr Fenster ist
- Spielmodus/Vollbild: Dock, Griff-Linie und Annäherungszone ganz weg
