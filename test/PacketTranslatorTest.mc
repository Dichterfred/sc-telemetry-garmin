import Toybox.Lang;
import Toybox.Test;

//! Baut ein Paket so, wie es der PC schickt. Windows kürzt auf 20 Byte.
(:debug)
function pcPacket(type as Number, part as Number, text as String) as ByteArray {
    var p = [0x53, 0x43, 2, 0, 80, 43, 100, 72, type, part, 1]b;
    p.addAll(text.toUtf8Array() as ByteArray);
    return p.size() > 20 ? p.slice(0, 20) : p;
}

//! Name und Location im Wechsel. Byte 9 ist 1 oder 2 und darf nicht stören.
(:test)
function showsNameAndLocation(logger as Logger) as Boolean {
    var t = new PacketTranslator();
    var d = new TelemetryData();
    Test.assert(d.decode(t.translate(pcPacket(1, 1, "Fred")) as ByteArray));
    Test.assert(d.decode(t.translate(pcPacket(2, 2, "Hurston")) as ByteArray));
    Test.assertEqual(d.hunger() as Number, 80);
    Test.assertEqual(d.thirst() as Number, 43);
    Test.assertEqual(d.health() as Number, 100);
    Test.assertEqual(d.heartRate() as Number, 72);
    Test.assertEqual(d.playerName() as String, "Fred");
    Test.assertEqual(d.location() as String, "Hurston");
    // Neuer Ort mit gleicher Text-ID
    Test.assert(d.decode(t.translate(pcPacket(2, 2, "Crusader")) as ByteArray));
    Test.assertEqual(d.location() as String, "Crusader");
    return true;
}

//! Nach 9 Byte ist Schluss, auch mitten in einem Umlaut.
(:test)
function handlesCutText(logger as Logger) as Boolean {
    var t = new PacketTranslator();
    var d = new TelemetryData();
    d.decode(t.translate(pcPacket(1, 1, "Dichterfred")) as ByteArray);
    Test.assertEqual(d.playerName() as String, "Dichterfr");
    d.decode(t.translate(pcPacket(1, 1, "ABCDEFGHü")) as ByteArray);
    Test.assertEqual(d.playerName() as String, "ABCDEFGH");
    d.decode(t.translate(pcPacket(1, 1, "ABCDEFGü")) as ByteArray);
    Test.assertEqual(d.playerName() as String, "ABCDEFGü");
    var padded = pcPacket(1, 1, "Fred");
    padded.addAll([0, 0, 0]b);
    d.decode(t.translate(padded) as ByteArray);
    Test.assertEqual(d.playerName() as String, "Fred");
    return true;
}

(:test)
function menuClearsValues(logger as Logger) as Boolean {
    var t = new PacketTranslator();
    var d = new TelemetryData();
    d.decode(t.translate(pcPacket(1, 1, "Fred")) as ByteArray);
    Test.assert(t.isMenu([0]b));
    d.leaveGame();
    Test.assert(d.isLive() && !d.inGame);
    Test.assert(d.hunger() == null && d.playerName() == null);
    d.decode(t.translate(pcPacket(1, 1, "Fred")) as ByteArray);
    Test.assert(d.inGame);
    Test.assertEqual(d.playerName() as String, "Fred");
    return true;
}

(:test)
function acceptsVersion3(logger as Logger) as Boolean {
    var t = new PacketTranslator();
    var d = new TelemetryData();
    // Genau die 9 Byte aus Packet.getPayloadAsBytes(), nach dem Menü
    d.leaveGame();
    var p = [3, 80, 43, 100, 72, 1, 1, 0, 0x44]b;
    Test.assert(d.decode(t.translate(p) as ByteArray));
    Test.assert(d.inGame);
    Test.assertEqual(d.hunger() as Number, 80);
    Test.assertEqual(d.thirst() as Number, 43);
    Test.assertEqual(d.health() as Number, 100);
    Test.assertEqual(d.heartRate() as Number, 72);
    Test.assertEqual(d.playerName() as String, "D");
    // Vollständiger Text und anderer Teil-Index
    p = [3, 80, 43, 100, 72, 2, 2, 0]b;
    p.addAll("Hurston".toUtf8Array() as ByteArray);
    Test.assert(d.decode(t.translate(p) as ByteArray));
    Test.assertEqual(d.location() as String, "Hurston");
    return true;
}

(:test)
function rejectsInvalidPackets(logger as Logger) as Boolean {
    var t = new PacketTranslator();
    Test.assert(t.translate([]b) == null);
    Test.assert(t.translate([0]b) == null);
    Test.assert(t.translate([3, 1, 2]b) == null);
    Test.assert(t.translate([0x53, 0x43, 2, 0]b) == null);
    Test.assert(t.translate([9, 9, 9, 9, 9, 9, 9, 9, 9]b) == null);
    Test.assert(!t.isMenu([]b));
    return true;
}
