import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class ScTelemetryApp extends Application.AppBase {
    private var _data as TelemetryData;
    private var _receiver as BleReceiver;

    function initialize() {
        AppBase.initialize();
        _data = new TelemetryData();
        _receiver = new BleReceiver(_data);
    }

    function onStart(state as Dictionary?) as Void {
        _receiver.start();
    }

    function onStop(state as Dictionary?) as Void {
        _receiver.stop();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        return [new HudView(_data, _receiver), new HudDelegate(_data)];
    }
}
