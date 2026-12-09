import Toybox.Lang;
import Toybox.Application.Storage;

// Grade as index 0..10: A, A/B, B, B/C, C, C/D, D, D/E, E, E/F, F
module Grades {
    const SCHALL = ["A", "A/B", "B", "B/C", "C", "C/D", "D", "D/E", "E", "E/F", "F"];
    const KEY_HUSLER = "husler";

    function useHusler() {
        var v = Storage.getValue(KEY_HUSLER);
        return (v instanceof Boolean) ? v : false;
    }

    function toggleScale() {
        Storage.setValue(KEY_HUSLER, !useHusler());
    }

    // Activity type in the FIT file (Strava reads it from session.sport)
    const KEY_CLIMB = "sportClimb";

    function sportClimb() {
        var v = Storage.getValue(KEY_CLIMB);
        return (v instanceof Boolean) ? v : false;
    }

    function toggleSport() {
        Storage.setValue(KEY_CLIMB, !sportClimb());
    }

    function sportLabel() {
        return sportClimb() ? L.t(Rez.Strings.SportClimb) : L.t(Rez.Strings.SportMountaineering);
    }

    function name(i) {
        if (i == null || i < 0) { return ""; }
        if (!useHusler()) { return SCHALL[i]; }
        var k = i / 2 + 1;
        return (i % 2 == 0) ? "K" + k.format("%d") : "K" + k.format("%d") + "/" + (k + 1).format("%d");
    }

    function range(lo, hi) {
        if (lo == null || lo < 0) { return ""; }
        if (hi == null || hi == lo) { return name(lo); }
        return name(lo) + "–" + name(hi);
    }
}
