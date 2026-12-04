Neuer Auftrag: Gestalte die TASKBAR von DebSecOS. Es gelten alle Design-Regeln 1–23, „NICHTS KOPIEREN“ und das aktuelle Token-Blatt. Arbeite auf demselben Canvas weiter.

ZWECK
Die Taskbar zeigt, welche Apps offen sind, und startet die wenigen Apps, die man oft braucht. Sonst nichts. Workspaces, Uhr und Status bleiben in der Top-Bar, Live-Aktivitäten in der Kapsel. Die Taskbar doppelt davon nichts.

NICHTS KOPIEREN (gilt hier besonders)
- Kein macOS-Dock (keine Vergrößerung beim Hover, kein Spiegel-Sockel, keine Punkte unter den Icons im Dock-Stil, kein Papierkorb am Ende).
- Keine Windows-Taskleiste (kein Start-Knopf links/mittig, keine Suchleiste in der Leiste, kein Strich unter dem Icon im Windows-Stil, keine Widgets-Ecke).
- Kein GNOME-Dash, kein KDE-Panel-Look.
Die Taskbar braucht eine eigene Form und ein eigenes Signal für „offen“, „aktiv“ und „braucht Aufmerksamkeit“, das zur Kapsel und zum Signatur-Element passt.

INHALT
1. Angeheftete Apps (Standard: Browser, Dateien, Terminal, Phone). Anheften und Lösen per Rechtsklick, Reihenfolge per Ziehen.
2. Offene Apps, die nicht angeheftet sind, erscheinen dahinter, getrennt durch Abstand, nicht durch eine Linie (Regel 6).
3. Zustände pro App: geschlossen, offen, aktiv (fokussiert), mehrere Fenster (wie viele, ohne Zahl-Badge wenn möglich), braucht Aufmerksamkeit (urgent), startet gerade.
4. Klick auf eine App mit mehreren Fenstern: kleine Fensterliste als Popup (Titel als Text erlaubt, weil Inhalt). Keine Live-Vorschaubilder in Version 1 (Hardware-Budget). Zeig optional eine Variante mit statischem Vorschaubild als Vorschlag.
5. Multi-Monitor: Jeder Bildschirm hat seine eigene Taskbar und zeigt die Fenster dieses Bildschirms.

REGELN, DIE HIER BESONDERS GREIFEN
- Regel 20: nur Icons. Der App-Name erscheint als Tooltip nach 500 ms und für Screenreader. Kontextmenüs dürfen Text haben.
- Regel 21: Pro Element die Frage „Kann das weg?“. Keine Badges außer bei „braucht Aufmerksamkeit“.
- Regel 22 (Glas): Bar, Kapsel und ein Popup sind schon die 3 erlaubten Glasflächen. Die Taskbar ist deshalb standardmäßig FLACH (deckende Fläche aus den Tokens). Wenn du findest, dass sie Glas braucht, zeig es als Vorschlag mit Begründung und sag, welche andere Fläche dafür auf Glas verzichtet. Ändere die Regel nicht selbst.
- Regel 23: Einstellbar ist nur, was Werte ändert: Taskbar an/aus und Autohide an/aus. Keine Position links/rechts, keine Größenwahl.
- Eco-Modus, hell/dunkel, alle 6 Akzentfarben, 3 Skalierungsstufen und RTL müssen funktionieren.
- Spielmodus/Vollbild: Die Taskbar verschwindet komplett.

VARIANTEN
Zeig 2 bis 3 grundsätzlich verschiedene Ansätze (zum Beispiel: schwebende Pille unten, mittig / in die Top-Bar integriert / am Rand erst beim Annähern), jeweils auf dem Desktop von Screen 1. Empfiehl einen davon mit Begründung (Konsistenz mit Kapsel und Bar, Platzbedarf auf einem 1366×768-Laptop, Bedienbarkeit, Wiedererkennbarkeit). Arbeite die empfohlene Variante voll aus.

SCREENS (1920×1080, dunkel, wenn nicht anders genannt)
30a–c. Die Varianten im Vergleich.
31. Empfohlene Variante mit allen Zuständen aus „Inhalt 3“ in einer Detail-Tafel (vergrößert).
32. Fensterliste-Popup bei einer App mit 3 Fenstern.
33. Kontextmenü (Anheften/Lösen, Neues Fenster, Alle schließen).
34. Zusammenspiel: Top-Bar + Kapsel offen + Taskbar + offener Launcher in einem Bild. Prüf, dass nicht mehr als 3 Glasflächen sichtbar sind.
35. Dieselbe Taskbar hell, im Eco-Modus, mit 125-%-Skalierung und gespiegelt (RTL, nur Skizze).
36. 1366×768-Laptop mit zwei offenen Fenstern: Die Taskbar darf keinen Arbeitsplatz verschwenden. Zeig, wie Fenster und Taskbar sich den Platz teilen (reserviert oder Autohide).

LIEFERN
1. Die Screens.
2. Token-Ergänzung: Höhe, Icon-Größe, Abstand zwischen Icons, Abstand zum Bildschirmrand, Radius, Größe und Farbe der Zustands-Signale, Fensterlisten-Breite.
3. Bewegungs-Spezifikation: App startet, App schließt, Autohide ein/aus, Fensterliste öffnen. Dauer, Easing (die eine Kurve aus Regel 9), Reihenfolge.
4. Tastatur und Screenreader: Wie kommt man per Tastatur in die Taskbar, wie bewegt man sich, was liest der Screenreader vor.
5. Regel-Check für die Regeln 1–23, bezogen auf die Screens 30–36.
