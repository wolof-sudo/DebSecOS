Update für alle Screens. Name des OS ist jetzt „DebSecOS“ (statt „DeinOS“). Es gelten weiter alle bisherigen Regeln, „NICHTS KOPIEREN“ und das Token-Blatt. Die folgenden Punkte haben Vorrang, wo sie Bisherigem widersprechen.

A) NEUE AUSRICHTUNG
DebSecOS ist ein ruhiges Alltags-OS (Surfen, Dokumente, Medien, Dateien, Handy). Sicherheit ist ein eingebauter Vorteil, nicht das Thema.
- Kein Hacker-Look, keine eigene „Security“-Ecke. Streiche im Launcher (Screen 3) die Tool-Kategorien Netzwerk/Web/Passwörter/Forensik/Verschlüsselung.
- Die Security-Tools sind vorinstalliert und tauchen dort auf, wo man sie gerade braucht, als eine stille Aktion:
  · Dateien → Rechtsklick → „Inspect“ (was steckt wirklich in der Datei) und „Remove metadata“
  · Ordner → Rechtsklick → „Lock in vault“
  · Kontrollzentrum → WLAN → „Devices on this network“
- Ersetze in Screen 6 die Kombi „Terminal mit nmap-Scan“ durch: Dateimanager mit offenem Kontextmenü „Inspect“ und daneben das Ergebnis-Panel im OS-Stil (Typ, Metadaten, „Nothing hidden found“).
- Ersetze den Kapsel-Zustand „Scan läuft“ durch „Updates werden installiert“.

B) MINIMALISMUS (neue Regeln 20–22)
20. Keine Beschriftung unter oder neben Buttons. Ein Button ist ein Icon. Der Name erscheint nur als Tooltip (nach 500 ms Hover oder Long-Press) und für Screenreader. Text bleibt nur, wo er der Inhalt ist: Titel, Werte, Dateinamen, Nachrichten, Einstellungszeilen. Zeig in Screen 4 einen Tooltip als Beispiel.
21. Debloat: eine App pro Aufgabe, keine Willkommens-Touren, keine Tipp-Popups, keine Badges, außer es ist wirklich etwas zu tun. Prüfe jeden Screen mit der Frage „Kann noch ein Element weg?“ und nimm es weg, wenn ja.
22. Glas sparsam: Das Glas-Material ist eine Licht-Linse mit Brechung nur am Rand (Mitte klar), wenig Milchigkeit, kein animierter Glanz. Höchstens 3 Glasflächen gleichzeitig sichtbar: Bar, Kapsel und EIN offenes Popup (Launcher oder Kontrollzentrum). Nie auf Fenstern, Listen, Karten oder Buttons innerhalb einer Fläche. Im Eco-Modus komplett aus.
Regel 6 ändert sich: „keine Icons, wo Text klarer ist“ gilt nur noch für Inhalte, nicht für Buttons. Regel 13 (Text-Chips in der Kapsel) bleibt, weil das Navigation ist und keine Buttons. Wenn du das anders lösen würdest, schreib es als Vorschlag dazu.

C) HANDY SPIEGELN, JETZT ECHT
Das Handy-Fenster zeigt den echten Live-Bildschirm des Handys, nicht nur Benachrichtigungen. Dafür gibt es eine eigene kleine Android-App „Mirror“ im selben Design, die nichts anderes kann.
- Ersetze 17b: Android gespiegelt = Live-Bild in einem schwebenden, abgerundeten Fenster, NUR ANSEHEN (keine Steuerung, keine Werkzeugleiste außer Stopp). 17c (iPhone, nur ansehen) bleibt.
- Neuer Screen 17e: Desktop-Seite der Kopplung: großer 6-stelliger Code, darunter nichts außer einem kleinen Stopp-Icon.
- Neue Screens 20a–20c (Android, 1080×2400, dunkel):
  20a. Suche nach Desktops: Glaskarte mit Liste gefundener Desktops (Monitor-Icon + Name), ein Haken bei gekoppelten Geräten. Leerzustand mit einer einzigen grauen Zeile.
  20b. Erstkopplung: Code-Feld mit 6 großen Ziffern, ein runder Akzent-Button (Spiegeln-Icon), sonst nichts.
  20c. Spiegelt gerade: derselbe runde Button in Rot mit Stopp-Icon, eine kleine graue Statuszeile.
  Hintergrund: eigener ruhiger Verlauf, die Karte ist die einzige Glasfläche.

D) NEUE SCREENS AUS DEN DO'S & DON'TS (1920×1080, dunkel)
21. Suche: Launcher mit Ergebnissen aus Apps, Einstellungen und Dateien, gruppiert, das erste Ergebnis hervorgehoben.
22. Einstellungen: eine einzige App, flache Liste mit Suche oben, Bereiche Netzwerk, Bluetooth, Anzeige, Ton, Benachrichtigungen, Datenschutz, Suche, Updates, Standard-Apps, Bedienungshilfen, Erweitert. Zeig die Seite „Benachrichtigungen“ mit Regeln pro App (zeigen / still / aus, Priorität).
23. Einstellungen → Datenschutz: was wo gespeichert ist (Tresore, Browserdaten, zuletzt benutzte Dateien, Zwischenablage), je ein Löschen-Icon. Deutlicher, ruhiger Satz: „DebSecOS collects no data.“
24. Einstellungen → Updates: Sicherheitsupdates laufen still, alles andere auf Wunsch, „Später erinnern“ (1 Tag / 1 Woche), nie automatischer Neustart.
25. Erweitert-Schalter: dieselbe Einstellungsseite einmal normal, einmal mit eingeschaltetem „Advanced“ (zusätzliche Zeilen erscheinen inline, keine zweite App).
26. Fenster-Layouts: Layout-Auswahl (Hälften, Drittel, Viertel) als kleines Popup an einer Fensterkante, plus Übersicht aller Arbeitsbereiche mit Live-Vorschau.
27. Leistung: Kapsel-Kachel „System“ (CPU, RAM, Temperatur) und eine schlichte Prozessliste mit „Beenden“-Icon.
28. Bedienungshilfen: Skalierung, hoher Kontrast, weniger Bewegung, großer Mauszeiger, Screenreader, Sprachsteuerung.
29. Spielmodus: Vollbild-Spiel, oben nur ein winziger Hinweis in der Kapsel, dass Benachrichtigungen pausiert sind.

E) REGEL-CHECK
Ergänze das Artboard „Regel-Check“ um die Regeln 20–22 und alle neuen Screens. Markiere jeden Screen, der Regel 20 oder 22 verletzt, und korrigiere ihn.
