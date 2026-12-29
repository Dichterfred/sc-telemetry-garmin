# SC Telemetrie für Garmin fēnix 7

Watch-App (Monkey C, SDK 9.3.1, API 5.2.0) für `fenix7`, `fenix7pro` und `fenix7pronowifi` (Pro Solar ohne WLAN).

## Starten

1. Ordner in VS Code öffnen.
2. `Strg+F5` drücken und das Gerät wählen. Für die Pro Solar mit WLAN: `fenix7pro`.

Auf die Uhr: `Monkey C: Build for Device`, dann die `.prg` nach `GARMIN/APPS` kopieren.

## Verbindung zum PC

Der PC bietet einen GATT-Service an, die Uhr sucht ihn, verbindet sich und abonniert die Daten. Bricht die Verbindung ab oder kommen 15 s lang keine Daten, sucht die Uhr neu.

- Service: `aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa`
- Wert (Notify): `aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaab`

Das sind die Vorgaben. Beide UUIDs lassen sich in der Connect App unter den Einstellungen der App ändern und gelten nach einem Neustart der App auf der Uhr. Das PC-Programm muss dieselben UUIDs verwenden. Bei einer ungültigen UUID zeigt die Uhr BLE AUS, ein leeres Feld nutzt die Vorgabe. Die Einstellungen erscheinen nur, wenn die App aus dem Connect IQ Store kommt (auch als Beta).

Im Menü sendet der PC ein einzelnes Byte `0x00`, die Uhr zeigt dann NICHT IM SPIEL. Im Spiel sendet er abwechselnd Name und Location:

| Byte | Inhalt |
|---|---|
| 0 | Version `0x03` |
| 1 | Hunger 0-100 % |
| 2 | Durst 0-100 % |
| 3 | Gesundheit 0-100 % |
| 4 | Herzfrequenz in bpm, höchstens 254 |
| 5 | Textart: 1 Name, 2 Location |
| 6 | Teil-Index, wird ignoriert |
| 7 | Text-ID |
| ab 8 | Text |

In den Bytes 1-4 bedeutet 255 "unbekannt". Kommen nur 20 Byte pro Nachricht an, bleiben 12 Byte für den Text.

Das ältere Format mit "SC", Version und Zähler davor wird auch erkannt.

`PacketTranslator` in `source/BleReceiver.mc` prüft die Pakete und gibt sie an `TelemetryData` weiter.

## Anzeige

- Füllstände sind normalerweise hellblau, die Icons haben feste eigene Farben.
- Bei Hunger, Durst und Gesundheit werden Zahl und Füllstand ab 50 % gelb und ab 30 % rot.
- Der Herzring reicht von 40 bis 230 bpm.
- Nach 10 s ohne Paket werden die Werte grau und es erscheint KEIN SIGNAL.
- Bei LIVE bleibt das Display beleuchtet. Helligkeit: `LIVE_LIGHT` in `source/HudView.mc`.
- Badge-Inhalte: `drawBadgeContent()` in `source/HudView.mc`.
