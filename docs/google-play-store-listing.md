# Google-Play-Store-Eintrag

Diese Datei enthält die freigegebenen deutschen Texte und den reproduzierbaren
Asset-Workflow für den Haupt-Store-Eintrag von `net.flozi.capi`.

## Texte (de-DE)

### App-Name

`Capi – Care Pilot`

Zeichen: 17 von 30.

### Kurzbeschreibung

`Ernährung, Medikamente und Aktivität privat auf deinem Gerät dokumentieren`

Zeichen: 74 von 80.

### Vollständige Beschreibung

CarePilot bündelt deine persönliche Wellness-Dokumentation an einem Ort – lokal
auf deinem Gerät und ohne CarePilot-Konto.

Mit CarePilot kannst du:

• Mahlzeiten, Wasser und Nährwerte dokumentieren
• Medikamenten- und Supplementpläne anlegen, Erinnerungen nutzen und Einnahmen
festhalten
• Gewicht, Körpermaße, Aktivität und Erholung übersichtlich verfolgen
• Trends und Wochenberichte neutral einordnen
• Daten lokal sichern und bei Bedarf exportieren

Privatsphäre standardmäßig:

Deine Daten liegen verschlüsselt auf deinem Gerät. CarePilot verwendet keine
Werbung und keine Analyse-Tracker. Ein CarePilot-Backend ist nicht erforderlich.
Optionale externe Dienste bleiben deaktiviert, bis du sie selbst einrichtest.

Wichtiger Hinweis:

CarePilot ist kein Medizinprodukt und ersetzt keine ärztliche Beratung. Die App
stellt keine Diagnosen oder Behandlungsanweisungen bereit und ist nicht für
Notfälle gedacht. Ändere Medikamente oder Dosierungen nicht aufgrund von
App-Inhalten. Wende dich bei medizinischen Fragen an qualifiziertes
Fachpersonal.

Zeichen: 1.048 von 4.000.

## Assets

Alle finalen Dateien liegen unter
`docs/store-assets/google-play/de-DE/`:

- `app-icon-512.png`
- `feature-graphic-1024x500.jpg`
- `01-heute-1080x1920.jpg`
- `02-ernaehrung-1080x1920.jpg`
- `03-medikamente-1080x1920.jpg`
- `04-trends-1080x1920.jpg`
- `tablet-7-heute-1920x1080.jpg`
- `tablet-10-ernaehrung-1920x1080.jpg`

Die Screenshots zeigen echte CarePilot-Widgets mit synthetischen Beispieldaten.
Sie enthalten keine echten Gesundheitsdaten.

## Assets neu erzeugen

Voraussetzungen:

- macOS mit `sips`
- Flutter SDK im `PATH`
- installierte Projektabhängigkeiten (`flutter pub get`)

Vom Repository-Stamm aus:

```bash
flutter test tool/store_assets/google_play_assets_test.dart
```

Der Test lädt Roboto und Material Icons aus dem aktiven Flutter SDK, rendert die
deutschen CarePilot-Widgets und schreibt die Play-Store-Dateien direkt nach
`docs/store-assets/google-play/de-DE/`. Er prüft beim Rendern auch auf
Flutter-Layoutfehler.

Nach Änderungen immer zusätzlich kontrollieren:

```bash
sips -g pixelWidth -g pixelHeight -g format -g hasAlpha \
  docs/store-assets/google-play/de-DE/*
```

Erwartet werden:

- Icon: 512 × 512, PNG, Alphakanal erlaubt
- Feature-Grafik: 1024 × 500, JPEG, kein Alphakanal
- Screenshots: 1080 × 1920, JPEG, kein Alphakanal
- Tablet-Screenshots: 1920 × 1080, JPEG, kein Alphakanal

## In der Play Console aktualisieren

1. Google Play Console öffnen und `Capi – Care Pilot` auswählen.
2. Zu **Store-Präsenz → Store-Einträge → Haupt-Store-Eintrag** wechseln.
3. Sprache **Deutsch (de-DE)** auswählen.
4. App-Name, Kurzbeschreibung und vollständige Beschreibung aus dieser Datei
   übernehmen.
5. Icon, Feature-Grafik und die vier Telefon-Screenshots in der oben
   aufgeführten Reihenfolge hochladen.
6. `tablet-7-heute-1920x1080.jpg` für das 7"-Tablet und
   `tablet-10-ernaehrung-1920x1080.jpg` für das 10"-Tablet hochladen.
7. Vorschau auf abgeschnittene Texte oder Bilder prüfen.
8. Änderungen speichern und gegebenenfalls zur Überprüfung einreichen.

Die Beschreibung bleibt bewusst sachlich: keine Diagnose-, Behandlungs-,
Sicherheits- oder Wirksamkeitsversprechen ergänzen.
