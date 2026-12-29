import Toybox.Lang;
import Toybox.WatchUi;

//! START oder Tippen schaltet Demo-Werte ein und aus.
class HudDelegate extends WatchUi.BehaviorDelegate {
    private var _data as TelemetryData;

    function initialize(data as TelemetryData) {
        BehaviorDelegate.initialize();
        _data = data;
    }

    function onSelect() as Boolean {
        _data.toggleDemo();
        WatchUi.requestUpdate();
        return true;
    }
}
