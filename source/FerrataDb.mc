import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

// Databáze českých ferrat (OpenStreetMap, resources/data/ferraty.json)
// položka: { "n": název, "la": lat, "lo": lon, "v": [[varianta, obtížnost od, do], ...] }
class FerrataDb {

    var items = [] as Array;

    function initialize() {
        var d = WatchUi.loadResource(Rez.JsonData.Ferraty);
        if (d instanceof Array) { items = d; }
    }

    // vzdálenost v metrech (pro krátké vzdálenosti stačí rovinná aproximace)
    static function dist(lat1, lon1, lat2, lon2) {
        var k = Math.PI / 180.0;
        var x = (lon2 - lon1) * k * Math.cos((lat1 + lat2) / 2.0 * k);
        var y = (lat2 - lat1) * k;
        return Math.sqrt(x * x + y * y) * 6371000.0;
    }

    // nejbližší ferraty: pole [index, vzdálenost m], seřazené, max n
    function nearest(lat, lon, n) {
        var res = [] as Array;
        for (var i = 0; i < items.size(); i++) {
            var f = items[i] as Dictionary;
            var d = dist(lat, lon, f["la"] as Float, f["lo"] as Float);
            // vložení na správné místo
            var j = res.size();
            while (j > 0 && ((res[j - 1] as Array)[1] as Float) > d) { j--; }
            res = res.slice(0, j).addAll([[i, d]]).addAll(res.slice(j, null));
            if (res.size() > n) { res = res.slice(0, n); }
        }
        return res;
    }

    function get(i) {
        return items[i] as Dictionary;
    }

    function variants(i) {
        return (get(i)["v"]) as Array;
    }

    // rozsah obtížností celé ferraty [lo, hi]
    function gradeRange(i) {
        var lo = 10;
        var hi = 0;
        var vs = variants(i);
        for (var j = 0; j < vs.size(); j++) {
            var v = vs[j] as Array;
            if ((v[1] as Number) < lo) { lo = v[1]; }
            if ((v[2] as Number) > hi) { hi = v[2]; }
        }
        return [lo, hi];
    }
}
