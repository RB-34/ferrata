import Toybox.Lang;
import Toybox.Activity;
import Toybox.ActivityRecording;
import Toybox.Attention;
import Toybox.FitContributor;
import Toybox.Position;
import Toybox.System;
import Toybox.Time;
import Toybox.Timer;
import Toybox.Weather;
import Toybox.WatchUi;

enum {
    STATE_IDLE,
    STATE_RECORDING,
    STATE_PAUSED,
    STATE_DONE
}

enum {
    SEG_TRANSFER,
    SEG_FERRATA
}

// One section of the day: a ferrata (or part of it), or a transfer
class Section {
    var index;
    var type;
    var name = "";           // ferrata name
    var variant = "";        // variant / part
    var dbIndex = -1;        // database index (-1 = unknown)
    var gradeLo = -1;
    var gradeHi = -1;

    var startMs = 0;
    var startAscent = 0;
    var startDescent = 0;
    var startDist = 0.0;

    var durationMs = 0;
    var movingMs = 0;
    var ascent = 0;
    var descent = 0;
    var distance = 0.0;
    var hrSum = 0;
    var hrCount = 0;
    var hrMax = 0;

    function initialize(i, t) {
        index = i;
        type = t;
    }

    function title() {
        if (type == SEG_TRANSFER) { return L.t(Rez.Strings.Transfer); }
        var t = (name != null && name.length() > 0) ? name : "Ferrata";
        if (variant != null && variant.length() > 0) { t = t + " – " + variant; }
        return t;
    }

    function gradeText() {
        return (type == SEG_FERRATA) ? Grades.range(gradeLo, gradeHi) : "";
    }

    function avgHr() {
        return (hrCount > 0) ? hrSum / hrCount : null;
    }
}

class FerrataModel {

    const VS_WINDOW = 30;
    const P_STEP = 300;
    const STORM_DROP = 2.0;
    const SUN_WARN = [60, 30];
    const NEAR_M = 150;              // ferrata start closer than 150 m
    const WALK_SECS = 240;           // 4 min of walking = suggest a transfer

    var state = STATE_IDLE;
    var session = null;
    var gpsQuality = Position.QUALITY_NOT_AVAILABLE;
    var db = null;

    var sections = [] as Array;
    var current = null;
    var pendingStart = null;         // snapshot taken when LAP was pressed

    var vertSpeed = 0.0;
    var _altBuf = [] as Array;
    var _tick = 0;

    var _pBuf = [] as Array;
    var pressureDrop = null;
    var _stormAlertAt = 0;

    var sunset = null;
    var _sunWarned = [] as Array;

    var _suggestedFerrata = -1;
    var _walkSecs = 0;
    var _walkSuggested = false;

    var _timer = null;
    var _fVs = null;
    var _fLapName = null;
    var _fLapGrade = null;
    var _fSecFerrata = null;
    var _fSecTransfer = null;
    var _fHardest = null;
    var _fCount = null;

    function initialize() {
        db = new FerrataDb();
        enableGps();
        _timer = new Timer.Timer();
        _timer.start(method(:onTick), 1000, true);
    }

    // Most accurate available mode (multi-GNSS, L1+L5), otherwise default
    function enableGps() {
        var opts = { :acquisitionType => Position.LOCATION_CONTINUOUS } as Dictionary;
        if (Position has :hasConfigurationSupport) {
            if (Position has :CONFIGURATION_GPS_GLONASS_GALILEO_BEIDOU_L1_L5
                && Position.hasConfigurationSupport(Position.CONFIGURATION_GPS_GLONASS_GALILEO_BEIDOU_L1_L5)) {
                opts[:configuration] = Position.CONFIGURATION_GPS_GLONASS_GALILEO_BEIDOU_L1_L5;
            } else if (Position has :CONFIGURATION_GPS_GLONASS_GALILEO_BEIDOU_L1
                && Position.hasConfigurationSupport(Position.CONFIGURATION_GPS_GLONASS_GALILEO_BEIDOU_L1)) {
                opts[:configuration] = Position.CONFIGURATION_GPS_GLONASS_GALILEO_BEIDOU_L1;
            }
        }
        Position.enableLocationEvents(opts, method(:onPosition));
    }

    function stop() {
        if (_timer != null) { _timer.stop(); }
        Position.enableLocationEvents(Position.LOCATION_DISABLE, method(:onPosition));
    }

    function onPosition(info as Position.Info) as Void {
        gpsQuality = info.accuracy;
    }

    function position() {
        var p = Position.getInfo();
        if (p != null && p.position != null && p.accuracy >= Position.QUALITY_POOR) {
            return p.position.toDegrees();
        }
        return null;
    }

    // ---------- Recording ----------

    function ensureSession() {
        if (session != null) { return; }
        session = ActivityRecording.createSession({
            :name => "Ferrata",
            :sport => Grades.sportClimb() ? Activity.SPORT_ROCK_CLIMBING : Activity.SPORT_MOUNTAINEERING,
            :subSport => Activity.SUB_SPORT_GENERIC
        });
        _fVs = session.createField("vert_speed", 0, FitContributor.DATA_TYPE_FLOAT,
            { :mesgType => FitContributor.MESG_TYPE_RECORD, :units => "m/min" });
        _fLapName = session.createField("segment", 1, FitContributor.DATA_TYPE_STRING,
            { :mesgType => FitContributor.MESG_TYPE_LAP, :count => 40 });
        _fLapGrade = session.createField("grade", 2, FitContributor.DATA_TYPE_STRING,
            { :mesgType => FitContributor.MESG_TYPE_LAP, :count => 8 });
        _fSecFerrata = session.createField("ferrata_min", 3, FitContributor.DATA_TYPE_UINT16,
            { :mesgType => FitContributor.MESG_TYPE_SESSION, :units => "min" });
        _fSecTransfer = session.createField("transfer_min", 4, FitContributor.DATA_TYPE_UINT16,
            { :mesgType => FitContributor.MESG_TYPE_SESSION, :units => "min" });
        _fHardest = session.createField("hardest", 5, FitContributor.DATA_TYPE_STRING,
            { :mesgType => FitContributor.MESG_TYPE_SESSION, :count => 8 });
        _fCount = session.createField("ferratas", 6, FitContributor.DATA_TYPE_UINT8,
            { :mesgType => FitContributor.MESG_TYPE_SESSION });
        sections = [] as Array;
        current = null;
    }

    // first section after START
    function startWith(seg) {
        ensureSession();
        session.start();
        state = STATE_RECORDING;
        markLap();
        beginSection(seg);
        vibe(1);
    }

    function resume() {
        if (session != null) { session.start(); }
        state = STATE_RECORDING;
        vibe(1);
    }

    function pause() {
        if (session != null && session.isRecording()) { session.stop(); }
        state = STATE_PAUSED;
        vibe(1);
    }

    // snapshot of values at the moment LAP is pressed
    function markLap() {
        var info = Activity.getActivityInfo();
        pendingStart = {
            :ms => (info != null && info.timerTime != null) ? info.timerTime : 0,
            :asc => (info != null && info.totalAscent != null) ? info.totalAscent : 0,
            :desc => (info != null && info.totalDescent != null) ? info.totalDescent : 0,
            :dist => (info != null && info.elapsedDistance != null) ? info.elapsedDistance : 0.0
        };
    }

    // seg: prepared Section (type, name, grade); the model fills in the timing
    function beginSection(seg) {
        if (current != null) {
            closeCurrent(true);
        }
        var s = seg as Section;
        s.index = sections.size() + 1;
        var p = pendingStart;
        if (p == null) { markLap(); p = pendingStart; }
        s.startMs = p[:ms];
        s.startAscent = p[:asc];
        s.startDescent = p[:desc];
        s.startDist = p[:dist];
        pendingStart = null;
        current = s;
        _walkSecs = 0;
        _walkSuggested = false;
    }

    function closeCurrent(writeLap) {
        updateSection();
        var c = current as Section;
        if (_fLapName != null) {
            var t = c.title();
            if (t.length() > 39) { t = t.substring(0, 39); }
            _fLapName.setData(t);
            _fLapGrade.setData(c.gradeText());
        }
        if (writeLap && session != null) { session.addLap(); }
        sections.add(c);
        current = null;
    }

    function save() {
        if (session == null) { return; }
        if (current != null) { closeCurrent(false); }
        var sum = summary();
        _fSecFerrata.setData((sum[:ferrataMs] / 60000).toNumber());
        _fSecTransfer.setData((sum[:transferMs] / 60000).toNumber());
        _fHardest.setData(Grades.name(sum[:hardest]));
        _fCount.setData(sum[:ferratas]);
        session.save();
        session = null;
        state = STATE_DONE;
    }

    function discard() {
        if (session != null) { session.discard(); session = null; }
        sections = [] as Array;
        current = null;
        state = STATE_IDLE;
    }

    function newDay() {
        sections = [] as Array;
        current = null;
        state = STATE_IDLE;
    }

    // ---------- Summary ----------

    function allSections() {
        var all = [] as Array;
        all.addAll(sections);
        if (current != null) { all.add(current); }
        return all;
    }

    function summary() {
        var fMs = 0;
        var tMs = 0;
        var hardest = -1;
        var names = [] as Array;
        var all = allSections();
        for (var i = 0; i < all.size(); i++) {
            var s = all[i] as Section;
            if (s.type == SEG_FERRATA) {
                fMs += s.durationMs;
                var g = (s.gradeHi >= 0) ? s.gradeHi : s.gradeLo;
                if (g > hardest) { hardest = g; }
                var key = (s.name != null && s.name.length() > 0) ? s.name : "?" + s.index;
                if (names.indexOf(key) < 0) { names.add(key); }
            } else {
                tMs += s.durationMs;
            }
        }
        return { :ferrataMs => fMs, :transferMs => tMs, :hardest => hardest, :ferratas => names.size() };
    }

    // ---------- Periodic updates ----------

    function onTick() as Void {
        _tick += 1;
        var info = Activity.getActivityInfo();

        if (info != null && info.altitude != null) {
            _altBuf.add([_tick, info.altitude]);
            while (_altBuf.size() > 0 && _tick - (_altBuf[0] as Array)[0] > VS_WINDOW) {
                _altBuf = _altBuf.slice(1, null);
            }
            if (_altBuf.size() >= 2) {
                var a = _altBuf[0] as Array;
                var b = _altBuf[_altBuf.size() - 1] as Array;
                var dt = b[0] - a[0];
                if (dt > 0) { vertSpeed = (b[1] - a[1]) * 60.0 / dt; }
            }
        }

        if (state == STATE_RECORDING && current != null) {
            var c = current as Section;
            updateSection();
            var spd = (info != null && info.currentSpeed != null) ? info.currentSpeed : 0.0;
            var moving = spd > 0.25 || vertSpeed.abs() > 1.5;
            if (moving) { c.movingMs += 1000; }
            var hr = (info != null) ? info.currentHeartRate : null;
            if (hr != null && hr > 0) {
                c.hrSum += hr;
                c.hrCount += 1;
                if (hr > c.hrMax) { c.hrMax = hr; }
            }
            if (_fVs != null) { _fVs.setData(vertSpeed); }

            // on a ferrata, but it looks like walking now
            if (c.type == SEG_FERRATA && !_walkSuggested) {
                if (spd > 0.9 && vertSpeed.abs() < 3.0) { _walkSecs += 1; } else { _walkSecs = 0; }
                if (_walkSecs >= WALK_SECS) {
                    _walkSuggested = true;
                    alert(L.t(Rez.Strings.AlertWalking));
                }
            }
            // transfer and close to a ferrata start
            if (c.type == SEG_TRANSFER && _tick % 15 == 0) { checkNearFerrata(); }
        }

        if (_tick % 60 == 1) { updateSun(); }
        if (_tick % P_STEP == 1) { updatePressure(info); }

        WatchUi.requestUpdate();
    }

    function checkNearFerrata() {
        var pos = position();
        if (pos == null || db == null) { return; }
        var near = db.nearest(pos[0], pos[1], 1);
        if (near.size() == 0) { return; }
        var n = near[0] as Array;
        if ((n[1] as Float) <= NEAR_M && n[0] != _suggestedFerrata) {
            _suggestedFerrata = n[0];
            var f = db.get(n[0]);
            alert((L.t(Rez.Strings.AlertApproach) + " ") + (f["n"] as String));
        }
    }

    function updateSection() {
        var info = Activity.getActivityInfo();
        if (info == null || current == null) { return; }
        var c = current as Section;
        if (info.timerTime != null) { c.durationMs = info.timerTime - c.startMs; }
        if (info.totalAscent != null) { c.ascent = info.totalAscent - c.startAscent; }
        if (info.totalDescent != null) { c.descent = info.totalDescent - c.startDescent; }
        if (info.elapsedDistance != null) { c.distance = info.elapsedDistance - c.startDist; }
    }

    function updatePressure(info) {
        if (info == null || info.meanSeaLevelPressure == null) { return; }
        var now = Time.now().value();
        _pBuf.add([now, info.meanSeaLevelPressure / 100.0]);
        while (_pBuf.size() > 0 && now - (_pBuf[0] as Array)[0] > 3600 + P_STEP) {
            _pBuf = _pBuf.slice(1, null);
        }
        if (_pBuf.size() >= 2) {
            var first = _pBuf[0] as Array;
            var last = _pBuf[_pBuf.size() - 1] as Array;
            if (last[0] - first[0] >= 1800) {
                pressureDrop = (first[1] - last[1]) * 3600.0 / (last[0] - first[0]);
                if (pressureDrop >= STORM_DROP && state == STATE_RECORDING
                        && now - _stormAlertAt > 1800) {
                    _stormAlertAt = now;
                    alert(L.t(Rez.Strings.AlertPressure));
                }
            }
        }
    }

    function updateSun() {
        var loc = null;
        var pinfo = Position.getInfo();
        if (pinfo != null && pinfo.accuracy >= Position.QUALITY_POOR) { loc = pinfo.position; }
        if (loc == null) {
            var cc = Weather.getCurrentConditions();
            if (cc != null) { loc = cc.observationLocationPosition; }
        }
        if (loc == null) { return; }
        sunset = Weather.getSunset(loc, Time.now());

        var left = minutesToSunset();
        if (left == null || state != STATE_RECORDING) { return; }
        for (var i = 0; i < SUN_WARN.size(); i++) {
            var w = SUN_WARN[i];
            if (left <= w && left > 0 && _sunWarned.indexOf(w) < 0) {
                _sunWarned.add(w);
                alert((L.t(Rez.Strings.AlertSunset) + " ") + left.format("%d") + " min");
            }
        }
    }

    function minutesToSunset() {
        if (sunset == null) { return null; }
        return ((sunset as Time.Moment).value() - Time.now().value()) / 60;
    }

    // ---------- Alerts ----------

    var alertText = null;
    var alertUntil = 0;

    function alert(text) {
        alertText = text;
        alertUntil = _tick + 8;
        if (Attention has :vibrate) {
            Attention.vibrate([new Attention.VibeProfile(100, 600),
                new Attention.VibeProfile(0, 300), new Attention.VibeProfile(100, 600)]);
        }
        if (Attention has :playTone) {
            Attention.playTone(Attention.TONE_ALERT_HI);
        }
    }

    function activeAlert() {
        return (alertText != null && _tick < alertUntil) ? alertText : null;
    }

    function vibe(n) {
        if (!(Attention has :vibrate)) { return; }
        var p = [] as Array;
        for (var i = 0; i < n; i++) {
            if (i > 0) { p.add(new Attention.VibeProfile(0, 150)); }
            p.add(new Attention.VibeProfile(80, 200));
        }
        Attention.vibrate(p);
    }
}
