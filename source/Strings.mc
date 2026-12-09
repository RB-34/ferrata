import Toybox.Lang;
import Toybox.WatchUi;

// Localized UI strings (resources/strings, resources-ces/strings), cached after first load
module L {
    var _cache = {} as Dictionary;

    function t(id) as String {
        var v = _cache[id];
        if (v == null) {
            v = WatchUi.loadResource(id);
            _cache[id] = v;
        }
        return v as String;
    }
}
