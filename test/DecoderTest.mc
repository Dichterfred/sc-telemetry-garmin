import Toybox.Lang;
import Toybox.Test;

(:test)
function decodesVitalsAndName(logger as Logger) as Boolean {
    var d = new TelemetryData();
    var p = [0x53, 0x43, 2, 7, 52, 51, 92, 61, 1, 0x01, 1]b;
    p.addAll([0x46, 0x72, 0x65, 0x64]b);
    Test.assert(d.decode(p));
    Test.assertEqual(d.hunger() as Number, 52);
    Test.assertEqual(d.thirst() as Number, 51);
    Test.assertEqual(d.health() as Number, 92);
    Test.assertEqual(d.heartRate() as Number, 61);
    Test.assertEqual(d.playerName() as String, "Fred");
    Test.assert(d.isLive());
    return true;
}

//! Teile kommen vertauscht an, ein Umlaut ist auf zwei Pakete verteilt.
(:test)
function joinsLocationParts(logger as Logger) as Boolean {
    var d = new TelemetryData();
    var head = [0x53, 0x43, 2, 0, 255, 255, 255, 255, 2]b;
    var b = []b.addAll(head).addAll([0x12, 5, 0xBC, 0x64]b);
    var a = []b.addAll(head).addAll([0x02, 5, 0x53, 0xC3]b);
    d.decode(b);
    Test.assert(d.location() == null);
    d.decode(a);
    Test.assertEqual(d.location() as String, "Süd");
    Test.assert(d.hunger() == null);
    // Neue Text-ID: alter Text bleibt, bis der neue vollständig ist
    d.decode([]b.addAll(head).addAll([0x02, 6, 0x4E]b));
    Test.assertEqual(d.location() as String, "Süd");
    return true;
}

(:test)
function rejectsForeignPackets(logger as Logger) as Boolean {
    var d = new TelemetryData();
    Test.assert(!d.decode([]b));
    Test.assert(!d.decode([0x53, 0x44, 2, 0, 1, 1, 1, 1]b));
    Test.assert(!d.decode([0x53, 0x43, 2, 0]b));
    Test.assert(!d.isLive());
    Test.assert(d.decode([0x53, 0x43, 1, 9]b));
    Test.assertEqual(d.v1Counter as Number, 9);
    return true;
}
