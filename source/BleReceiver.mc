import Toybox.Application;
import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! Verbindet sich mit dem PC und abonniert dessen Daten.
//! Ablauf: Profil registrieren, PC über die Service-UUID suchen, verbinden,
//! Benachrichtigungen einschalten. Bei Abbruch beginnt die Suche von vorn.
class BleReceiver extends BluetoothLowEnergy.BleDelegate {
    //! Vorgaben, falls die Einstellung in der Connect App leer ist
    private const SERVICE_UUID = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa";
    private const VALUE_UUID = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaab";
    //! So lange darf Verbinden dauern oder eine Verbindung ohne Daten bleiben
    private const TIMEOUT_MS = 15000;

    private enum LinkState {
        LINK_OFF,
        LINK_SCANNING,
        LINK_CONNECTING,
        LINK_CONNECTED
    }

    private var _data as TelemetryData;
    private var _packets as PacketTranslator = new PacketTranslator();
    private var _service as Uuid;
    private var _value as Uuid;
    private var _device as Device? = null;
    private var _state as LinkState = LINK_OFF;
    //! Letztes Lebenszeichen der Verbindung
    private var _since as Number = 0;
    var available as Boolean = false;

    function initialize(data as TelemetryData) {
        BleDelegate.initialize();
        _data = data;
        _service = BluetoothLowEnergy.stringToUuid(SERVICE_UUID);
        _value = BluetoothLowEnergy.stringToUuid(VALUE_UUID);
    }

    function start() as Void {
        try {
            _service = uuidSetting("serviceUuid", SERVICE_UUID);
            _value = uuidSetting("valueUuid", VALUE_UUID);
            BluetoothLowEnergy.setDelegate(self);
            BluetoothLowEnergy.registerProfile({
                :uuid => _service,
                :characteristics => [{
                    :uuid => _value,
                    :descriptors => [BluetoothLowEnergy.cccdUuid()]
                }]
            });
            available = true;
        } catch (e) {
            available = false;
            System.println("BLE-Start fehlgeschlagen: " + e.getErrorMessage());
        }
    }

    //! Liest eine UUID aus den Einstellungen der Connect App.
    //! Eine ungültige UUID löst eine Exception aus, die Uhr zeigt dann BLE AUS.
    private function uuidSetting(key as String, fallback as String) as Uuid {
        var value = Application.Properties.getValue(key);
        var text = value instanceof String ? cleanUuid(value) : "";
        return BluetoothLowEnergy.stringToUuid(text.length() == 0 ? fallback : text);
    }

    function stop() as Void {
        if (available) {
            disconnect();
            BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_OFF);
        }
    }

    //! Wird jede Sekunde aufgerufen. Löst hängende Verbindungen, die suchende
    //! Uhr bleibt dagegen ungestört.
    function keepAlive() as Void {
        if ((_state == LINK_CONNECTING || _state == LINK_CONNECTED)
                && System.getTimer() - _since > TIMEOUT_MS) {
            System.println("Zeitüberschreitung, suche neu");
            scan();
        }
    }

    function onProfileRegister(uuid as Uuid, status as Status) as Void {
        System.println("Profil registriert: " + status);
        if (status == BluetoothLowEnergy.STATUS_SUCCESS) {
            scan();
        } else {
            available = false;
            WatchUi.requestUpdate();
        }
    }

    private function scan() as Void {
        disconnect();
        _state = LINK_SCANNING;
        BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_SCANNING);
    }

    private function disconnect() as Void {
        _state = LINK_OFF;
        var device = _device;
        _device = null;
        if (device != null) {
            try {
                BluetoothLowEnergy.unpairDevice(device);
            } catch (e) {
                System.println("Trennen fehlgeschlagen: " + e.getErrorMessage());
            }
        }
    }

    function onScanResults(scanResults as BluetoothLowEnergy.Iterator) as Void {
        for (var r = scanResults.next(); r != null; r = scanResults.next()) {
            if (_state == LINK_SCANNING && hasService(r as ScanResult)) {
                connect(r as ScanResult);
            }
        }
    }

    private function hasService(result as ScanResult) as Boolean {
        var uuids = result.getServiceUuids();
        for (var u = uuids.next(); u != null; u = uuids.next()) {
            if (u.equals(_service)) {
                return true;
            }
        }
        return false;
    }

    private function connect(result as ScanResult) as Void {
        _state = LINK_CONNECTING;
        _since = System.getTimer();
        BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_OFF);
        try {
            _device = BluetoothLowEnergy.pairDevice(result);
        } catch (e) {
            // keepAlive() sucht nach Ablauf der Wartezeit neu
            System.println("Verbinden fehlgeschlagen: " + e.getErrorMessage());
        }
    }

    function onConnectedStateChanged(device as Device, state as BluetoothLowEnergy.ConnectionState) as Void {
        System.println("Verbindungsstatus: " + state);
        if (state == BluetoothLowEnergy.CONNECTION_STATE_CONNECTED) {
            if (_state == LINK_CONNECTING) {
                _device = device;
                _state = LINK_CONNECTED;
                _since = System.getTimer();
                subscribe(device);
            }
        } else if (_state == LINK_CONNECTED) {
            scan();
        }
        WatchUi.requestUpdate();
    }

    //! Benachrichtigungen einschalten: 01 00 in den CCCD schreiben.
    //! Klappt das nicht, verbindet keepAlive() nach der Wartezeit neu.
    private function subscribe(device as Device) as Void {
        var service = device.getService(_service);
        var value = service == null ? null : service.getCharacteristic(_value);
        var cccd = value == null ? null : value.getDescriptor(BluetoothLowEnergy.cccdUuid());
        if (cccd == null) {
            System.println("Service oder Wert fehlt am PC");
            return;
        }
        try {
            cccd.requestWrite([0x01, 0x00]b);
        } catch (e) {
            System.println("Abo fehlgeschlagen: " + e.getErrorMessage());
        }
    }

    function onDescriptorWrite(descriptor as Descriptor, status as Status) as Void {
        System.println("Abo: " + status);
    }

    function onCharacteristicChanged(characteristic as Characteristic, value as ByteArray) as Void {
        // Jede Nachricht zeigt, dass die Verbindung steht, auch eine unlesbare
        _since = System.getTimer();
        if (_packets.isMenu(value)) {
            _data.leaveGame();
        } else {
            var packet = _packets.translate(value);
            if (packet == null || !_data.decode(packet)) {
                System.println("Paket ungültig: " + value);
                return;
            }
        }
        WatchUi.requestUpdate();
    }
}

//! Entfernt Leerzeichen und Zeilenumbrüche, die beim Einfügen am Handy
//! entstehen, und schreibt alles klein.
function cleanUuid(text as String) as String {
    var out = "";
    var chars = text.toCharArray();
    for (var i = 0; i < chars.size(); i++) {
        if (chars[i] != ' ' && chars[i] != '\n' && chars[i] != '\r' && chars[i] != '\t') {
            out += chars[i];
        }
    }
    return out.toLower();
}

//! Übersetzt die Nachrichten des PCs in das Format von TelemetryData.decode().
//!
//! Außerhalb des Spiels sendet der PC ein einzelnes Byte 0x00, sonst:
//!   0     Version 0x03
//!   1-4   Hunger, Durst, Gesundheit in %, Puls in bpm (255 = unbekannt)
//!   5     Textart: 1 = Spielername, 2 = Location
//!   6     Teil-Index, wird ignoriert
//!   7     Text-ID
//!   8-    Text, endet mit dem Paket oder einem 0-Byte
//!
//! Das ältere Format mit "SC", Version und Zähler davor geht weiterhin.
//!
//! Der PC schickt jeden Text in genau einem Paket, deshalb gilt jeder Text
//! als vollständig. Was nicht in eine Nachricht passt, schneidet Windows ab.
class PacketTranslator {
    function initialize() {
    }

    //! @return true, wenn der PC meldet, dass kein Spiel läuft
    function isMenu(p as ByteArray) as Boolean {
        return p.size() == 1 && p[0] == 0;
    }

    //! @return Paket für TelemetryData, null = ungültig
    function translate(p as ByteArray) as ByteArray? {
        var o; // Position des ersten Werts (Hunger)
        if (p.size() >= 8 && p[0] == 0x53 && p[1] == 0x43) {
            o = 4;
        } else if (p.size() >= 5 && p[0] == 3) {
            o = 1;
        } else {
            return null;
        }
        var out = [0x53, 0x43, 0x02, 0, p[o], p[o + 1], p[o + 2], p[o + 3]]b;
        if (p.size() > o + 7) {
            var text = readText(p, o + 7);
            if (text.size() > 0) {
                out.addAll([p[o + 4], 0x01, p[o + 6]]b);
                out.addAll(text);
            }
        }
        return out;
    }

    //! Liest den Text und entfernt ein am Ende abgeschnittenes Zeichen.
    private function readText(p as ByteArray, start as Number) as ByteArray {
        var end = start;
        while (end < p.size() && p[end] != 0) {
            end++;
        }
        // Zum Anfang des letzten Zeichens gehen (Folgebytes sind 10xxxxxx)
        var last = end - 1;
        while (last > start && (p[last] & 0xC0) == 0x80) {
            last--;
        }
        if (last >= start) {
            var b = p[last];
            var length = b >= 0xF0 ? 4 : (b >= 0xE0 ? 3 : (b >= 0xC0 ? 2 : 1));
            if (last + length > end) {
                end = last;
            }
        }
        return p.slice(start, end);
    }
}
