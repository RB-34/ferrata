import Toybox.Application;
import Toybox.WatchUi;

var gModel = null;

class FerrataApp extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function onStart(state) {
        gModel = new FerrataModel();
    }

    function onStop(state) {
        if (gModel != null) { gModel.stop(); }
    }

    function getInitialView() {
        var view = new FerrataView();
        return [view, new FerrataDelegate(view)];
    }
}
