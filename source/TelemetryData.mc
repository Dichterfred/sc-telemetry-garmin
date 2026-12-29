import Toybox.Lang;
import Toybox.StringUtil;
import Toybox.System;

//! Letzter bekannter Stand und Decoder für die BLE-Pakete.
//!
//! Paketformat Version 2 (ohne Firmen-ID, maximal 27 Byte):
//!   0-1   Signatur 0x53 0x43 ("SC")
//!   2     Version 0x02
//!   3     Zähler 0-255
//!   4     Hunger in %      (255 = unbekannt)
//!   5     Durst in %       (255 = unbekannt)
//!   6     Gesundheit in %  (255 = unbekannt)
//!   7     Herzfrequenz bpm (255 = unbekannt)
//!   8     Textart: 0 = keiner, 1 = Spielername, 2 = Location
//!   9     obere 4 Bit: Teil-Index ab 0, untere 4 Bit: Anzahl Teile (1-4)
//!   10    Text-ID, ändert sich mit jedem neuen Text
//!   11-26 bis zu 16 Byte UTF-8
class TelemetryData {
    static const STALE_MS = 10000;
    static const MAX_PARTS = 4;

    var demo as Boolean = false;
    //! false, solange der PC meldet, dass kein Spiel läuft
    var inGame as Boolean = true;
    //! Zähler eines alten Version-1-Pakets, nur für den Empfangstest
    var v1Counter as Number? = null;

    private var _hunger as Number? = null;
    private var _thirst as Number? = null;
    private var _health as Number? = null;
    private var _heartRate as Number? = null;
    private var _name as String? = null;
    private var _location as String? = null;
    private var _lastPacket as Number? = null;

    // Index 0 = Name, 1 = Location
    private var _textId as Array<Number> = [-1, -1] as Array<Number>;
    private var _parts as Array<Array<ByteArray?> > = [[], []] as Array<Array<ByteArray?> >;

    function initialize() {
    }

    //! @return true, wenn das Paket zu dieser App gehört
    function decode(p as ByteArray) as Boolean {
        if (p.size() < 4 || p[0] != 0x53 || p[1] != 0x43) {
            return false;
        }
        if (p[2] == 1) {
            v1Counter = p[3];
            _lastPacket = System.getTimer();
            return true;
        }
        if (p[2] != 2 || p.size() < 8) {
            return false;
        }
        v1Counter = null;
        inGame = true;
        _lastPacket = System.getTimer();
        _hunger = percent(p[4]);
        _thirst = percent(p[5]);
        _health = percent(p[6]);
        _heartRate = p[7] == 255 ? null : p[7];
        if (p.size() > 11) {
            decodeText(p);
        }
        return true;
    }

    //! Der PC ist verbunden, aber im Menü. Alte Werte gelten dann nicht mehr.
    function leaveGame() as Void {
        inGame = false;
        v1Counter = null;
        _lastPacket = System.getTimer();
        _hunger = null;
        _thirst = null;
        _health = null;
        _heartRate = null;
        _name = null;
        _location = null;
    }

    private function percent(raw as Number) as Number? {
        if (raw == 255) {
            return null;
        }
        return raw > 100 ? 100 : raw;
    }

    private function decodeText(p as ByteArray) as Void {
        var kind = p[8] - 1;
        var index = p[9] >> 4;
        var count = p[9] & 0x0F;
        if (kind < 0 || kind > 1 || count < 1 || count > MAX_PARTS || index >= count) {
            return;
        }
        if (_textId[kind] != p[10] || _parts[kind].size() != count) {
            _textId[kind] = p[10];
            _parts[kind] = new Array<ByteArray?>[count];
        }
        _parts[kind][index] = p.slice(11, null);

        var all = []b;
        for (var i = 0; i < count; i++) {
            var part = _parts[kind][i];
            if (part == null) {
                return;
            }
            all.addAll(part);
        }
        try {
            var text = StringUtil.convertEncodedString(all, {
                :fromRepresentation => StringUtil.REPRESENTATION_BYTE_ARRAY,
                :toRepresentation => StringUtil.REPRESENTATION_STRING_PLAIN_TEXT,
                :encoding => StringUtil.CHAR_ENCODING_UTF8
            }) as String;
            if (kind == 0) {
                _name = text;
            } else {
                _location = text;
            }
        } catch (e) {
            // Ungültiges UTF-8: den letzten gültigen Text behalten
            System.println("Text verworfen: " + e.getErrorMessage());
        }
    }

    function toggleDemo() as Void {
        demo = !demo;
    }

    //! Millisekunden seit dem letzten Paket, null = noch keins
    function age() as Number? {
        var last = _lastPacket;
        return last == null ? null : System.getTimer() - last;
    }

    function isLive() as Boolean {
        var a = age();
        return a != null && a < STALE_MS;
    }

    function hunger() as Number? { return demo ? 45 : _hunger; }
    function thirst() as Number? { return demo ? 18 : _thirst; }
    function health() as Number? { return demo ? 92 : _health; }
    function heartRate() as Number? { return demo ? 61 : _heartRate; }
    function playerName() as String? { return demo ? "Dichterfred" : _name; }
    function location() as String? { return demo ? "Levski" : _location; }
}
