import Toybox.Application;
import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.Test;

(:test)
function cleansUuid(logger as Logger) as Boolean {
    Test.assertEqual(cleanUuid(" AAAAAAAA-aaaa-AAAA-aaaa-aaaaaaaaaaab \n"), "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaab");
    Test.assertEqual(cleanUuid("  "), "");
    return true;
}

(:test)
function defaultUuidsAreValid(logger as Logger) as Boolean {
    var service = Application.Properties.getValue("serviceUuid") as String;
    var value = Application.Properties.getValue("valueUuid") as String;
    var service2 = BluetoothLowEnergy.stringToUuid(service).toString();
    var value2 = BluetoothLowEnergy.stringToUuid(value).toString();
    logger.debug(service2 + " / " + value2);
    Test.assert(service2.toLower().equals(service));
    Test.assert(value2.toLower().equals(value));
    return true;
}

//! Eine ungültige UUID darf die App nicht beenden.
(:test)
function invalidUuidDisablesBle(logger as Logger) as Boolean {
    var old = Application.Properties.getValue("serviceUuid") as String;
    var bad = ["quatsch", "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa", "zaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa", "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"] as Array<String>;
    var ok = true;
    for (var i = 0; i < bad.size(); i++) {
        Application.Properties.setValue("serviceUuid", bad[i]);
        var r = new BleReceiver(new TelemetryData());
        r.start();
        logger.debug(bad[i] + " available=" + r.available);
        ok = ok && !r.available;
    }
    Application.Properties.setValue("serviceUuid", old);
    return ok;
}
