import Toybox.Lang;
import Toybox.Graphics;
import Toybox.WatchUi;
import Toybox.Activity;
import Toybox.Math;
import Toybox.Position;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;

module Pal {
    const BG = 0x000000;
    const TEXT = 0xFFFFFF;
    const SEC = 0x888780;
    const DIM = 0x5F5E5A;
    const ACCENT = 0xEF9F27;
    const RED = 0xF09595;
    const OK = 0x5DCAA5;
    const TRACK = 0x1C1C1B;
}

const PAGES = 3;
const F_LABEL = Graphics.FONT_XTINY;
const F_VALUE = Graphics.FONT_SMALL;
const F_TEXT = Graphics.FONT_TINY;
const JC = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
const JL = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
const JR = Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER;

// All dimensions are derived from the screen size (416 px reference)
// and the actual font heights, so the layout adapts to any watch.
class FerrataView extends WatchUi.View {

    var page = 0;

    var _w = 416;
    var _h = 416;
    var _cx = 208;
    var _cy = 208;
    var _r = 208;
    var _s = 1.0;
    var _vfBig = null;
    var _fL = F_LABEL;
    var _fV = F_VALUE;
    var _fT = F_TEXT;
    var _round = true;

    var _lh = 0;
    var _vh = 0;
    var _th = 0;
    var _bh = 0;

    function initialize() {
        View.initialize();
    }

    function onLayout(dc) {
        _w = dc.getWidth();
        _h = dc.getHeight();
        _cx = _w / 2;
        _cy = _h / 2;
        _r = (_w < _h ? _w : _h) / 2;
        _s = (_w < _h ? _w : _h) / 416.0;
        _round = System.getDeviceSettings().screenShape == System.SCREEN_SHAPE_ROUND;

        // vector fonts scaled to the screen; system fonts only as a fallback
        if (Graphics has :getVectorFont) {
            _vfBig = Graphics.getVectorFont({
                :face => ["RobotoCondensedBold", "RobotoCondensedRegular", "RobotoRegular"],
                :size => S(70)
            });
            var reg = ["RobotoCondensedRegular", "RobotoRegular"];
            var fl = Graphics.getVectorFont({ :face => reg, :size => S(28) });
            var ft = Graphics.getVectorFont({ :face => reg, :size => S(33) });
            var fv = Graphics.getVectorFont({
                :face => ["RobotoCondensedBold", "RobotoCondensedRegular", "RobotoRegular"],
                :size => S(40)
            });
            if (fl != null && ft != null && fv != null) { _fL = fl; _fT = ft; _fV = fv; }
        }
        _lh = dc.getFontHeight(_fL);
        _vh = dc.getFontHeight(_fV);
        _th = dc.getFontHeight(_fT);
        _bh = dc.getFontHeight(bigFont());
    }

    // ---------- Dimensions ----------

    function S(v) {
        return (v * _s).toNumber();
    }

    function bigFont() {
        return (_vfBig != null) ? _vfBig : Graphics.FONT_NUMBER_MEDIUM;
    }

    // half width of the round screen at height y (minus margin)
    function halfChord(y, margin) {
        if (!_round) { return _w / 2 - margin; }
        var dy = (y - _cy).abs();
        if (dy >= _r) { return 0; }
        var hw = Math.sqrt(_r * _r - dy * dy) - margin;
        return hw > 0 ? hw.toNumber() : 0;
    }

    function pairH() {
        return _lh + S(2) + _vh;
    }

    // top of a block of height `total` centred between top and bottom
    function startY(top, bottom, total) {
        var free = bottom - top - total;
        return top + (free > 0 ? free / 2 : 0);
    }

    // gap between n blocks: preferred size, shrunk so the content fits
    function fitGap(top, bottom, fixed, n, pref) {
        if (n <= 0) { return 0; }
        var g = (bottom - top - fixed) / n;
        if (g > pref) { g = pref; }
        if (g < 2) { g = 2; }
        return g;
    }

    // offset of two column centres from the axis for row y..y+h
    function colX(y, h) {
        var a = halfChord(y, S(30));
        var b = halfChord(y + h, S(30));
        var hw = (a < b) ? a : b;
        var c = hw / 2;
        var mx = S(95);
        return (c > mx) ? mx : c;
    }

    // ---------- Drawing ----------

    function onUpdate(dc) {
        dc.setColor(Pal.BG, Pal.BG);
        dc.clear();
        var m = gModel as FerrataModel;
        if (m == null) { return; }

        var top = drawHeader(dc, m);
        var bottom = _h - S(46);

        if (m.state == STATE_IDLE) {
            drawIdle(dc, m, top, bottom);
        } else if (m.state == STATE_DONE) {
            drawSummary(dc, m, top, bottom);
        } else if (page == 0) {
            drawMain(dc, m, top, _h - S(30));
        } else if (page == 1) {
            drawSections(dc, m, top, bottom);
        } else {
            drawSafety(dc, m, top, bottom);
        }

        if (m.state == STATE_RECORDING || m.state == STATE_PAUSED) { drawPageDots(dc); }

        var a = m.activeAlert();
        if (a != null) { drawAlert(dc, a); }
    }

    function text(dc, x, y, font, str, color, just) {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, str, just);
    }

    // label above value; y = top edge of the block
    function pair(dc, x, y, labelStr, valueStr, color) {
        text(dc, x, y + _lh / 2, _fL, labelStr, Pal.SEC, JC);
        text(dc, x, y + _lh + S(2) + _vh / 2, _fV, valueStr, color, JC);
    }

    // label/value pair in a column of limited width
    function pairW(dc, x, y, labelStr, valueStr, color, maxW) {
        text(dc, x, y + _lh / 2, _fL, fit(dc, labelStr, _fL, maxW), Pal.SEC, JC);
        text(dc, x, y + _lh + S(2) + _vh / 2, _fV, fit(dc, valueStr, _fV, maxW), color, JC);
    }

    function fit(dc, str, font, maxW) {
        if (dc.getTextWidthInPixels(str, font) <= maxW) { return str; }
        if (maxW <= 0) { return ""; }
        var t = str;
        while (t.length() > 1 && dc.getTextWidthInPixels(t + "…", font) > maxW) {
            t = t.substring(0, t.length() - 1);
        }
        return t + "…";
    }

    // returns the bottom edge of the header
    function drawHeader(dc, m) {
        var txt = "FERRATA";
        var col = Pal.SEC;
        if (m.state == STATE_RECORDING) { txt = L.t(Rez.Strings.HdrRecording); col = Pal.ACCENT; }
        else if (m.state == STATE_PAUSED) { txt = L.t(Rez.Strings.HdrPaused); col = Pal.RED; }
        else if (m.state == STATE_DONE) { txt = L.t(Rez.Strings.HdrSaved); col = Pal.OK; }

        var y = S(30) + _lh / 2;
        if (m.state == STATE_RECORDING && m.current != null) {
            var s = m.current as Section;
            var isF = s.type == SEG_FERRATA;
            var head = s.title();
            if (isF && s.variant != null && s.variant.length() > 0) { head = s.variant; }
            var hwh = halfChord(y - _lh / 2, S(14));
            txt = fit(dc, head, _fL, hwh * 2 - S(24));
            col = isF ? Pal.ACCENT : Pal.TEXT;
        }
        text(dc, _cx, y, _fL, txt, col, JC);
        if (m.state == STATE_RECORDING) {
            var tw = dc.getTextWidthInPixels(txt, _fL);
            dc.setColor(Pal.RED, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(_cx - tw / 2 - S(12), y, S(5));
        }
        var bottom = y + _lh / 2;
        if (m.state != STATE_DONE) {
            var q = m.gpsQuality;
            var gc = (q >= Position.QUALITY_GOOD) ? Pal.OK : ((q >= Position.QUALITY_POOR) ? Pal.ACCENT : Pal.RED);
            dc.setColor(gc, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(_cx, bottom + S(8), S(4));
            bottom += S(14);
        }
        return bottom + S(6);
    }

    function drawPageDots(dc) {
        var step = S(18);
        var y0 = _cy - step;
        for (var i = 0; i < PAGES; i++) {
            dc.setColor(i == page ? Pal.TEXT : Pal.DIM, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(_w - S(16), y0 + i * step, i == page ? S(4) : S(3));
        }
    }

    function drawAlert(dc, str) {
        var hh = _th + S(36);
        var hw = halfChord(_cy, S(20));
        dc.setColor(Pal.ACCENT, Pal.ACCENT);
        dc.fillRoundedRectangle(_cx - hw, _cy - hh / 2, hw * 2, hh, S(12));
        text(dc, _cx, _cy, _fT, fit(dc, str, _fT, hw * 2 - S(20)), Pal.BG, JC);
    }

    // ---------- Before start ----------

    function drawIdle(dc, m, top, bottom) {
        var q = m.gpsQuality;
        var gpsTxt = (q >= Position.QUALITY_GOOD) ? L.t(Rez.Strings.GpsReady)
            : ((q >= Position.QUALITY_POOR) ? L.t(Rez.Strings.GpsWeak) : L.t(Rez.Strings.GpsSearching));

        var pos = m.position();
        var near = (pos != null) ? m.db.nearest(pos[0], pos[1], 1) : [] as Array;
        var hasNear = near.size() > 0;

        var blockH = hasNear ? (_lh + S(2) + _th + S(2) + _lh) : pairH();
        var avail = bottom - top;
        // hints: 3 lines; if space is short, only the activity type, or nothing
        var hints = 3;
        var hintsH = _lh * 3 + S(12);
        if (_vh + blockH + hintsH + 4 > avail) { hints = 1; hintsH = _lh; }
        if (_vh + blockH + hintsH + 4 > avail) { hints = 0; hintsH = 0; }
        var fixed = _vh + blockH + hintsH;
        var gap = fitGap(top, bottom, fixed, hints > 0 ? 2 : 1, S(14));
        var total = fixed + gap * (hints > 0 ? 2 : 1);
        var y = startY(top, bottom, total);

        text(dc, _cx, y + _vh / 2, _fV, gpsTxt, q >= Position.QUALITY_POOR ? Pal.OK : Pal.TEXT, JC);
        y += _vh + gap;

        if (hasNear) {
            var n = near[0] as Array;
            var r = m.db.gradeRange(n[0]);
            text(dc, _cx, y + _lh / 2, _fL, L.t(Rez.Strings.NearestFerrata), Pal.SEC, JC);
            y += _lh + S(2);
            var hw = halfChord(y + _th / 2, S(24));
            text(dc, _cx, y + _th / 2, _fT, fit(dc, m.db.get(n[0])["n"] as String, _fT, hw * 2), Pal.TEXT, JC);
            y += _th + S(2);
            text(dc, _cx, y + _lh / 2, _fL, fmtKm(n[1]) + " · " + Grades.range(r[0], r[1]), Pal.SEC, JC);
            y += _lh;
        } else {
            var info = Activity.getActivityInfo();
            var alt = (info != null && info.altitude != null) ? info.altitude.toNumber().format("%d") + " m" : "-- m";
            pair(dc, _cx, y, L.t(Rez.Strings.Altitude), alt, Pal.TEXT);
            y += pairH();
        }
        y += gap;
        if (hints == 3) {
            text(dc, _cx, y + _lh / 2, _fL, L.t(Rez.Strings.HintStart), Pal.SEC, JC);
            text(dc, _cx, y + _lh + S(6) + _lh / 2, _fL, L.t(Rez.Strings.HintLap), Pal.SEC, JC);
            y += 2 * (_lh + S(6));
        }
        if (hints >= 1) {
            var hw2 = halfChord(y + _lh, S(16));
            text(dc, _cx, y + _lh / 2, _fL, fit(dc, Grades.sportLabel(), _fL, hw2 * 2), Pal.ACCENT, JC);
        }
    }

    // ---------- Main screen ----------

    function drawMain(dc, m, top, bottom) {
        var info = Activity.getActivityInfo();
        var c = m.current;
        var segH = (c != null) ? _th : 0;
        var fixed = _bh + pairH() * 2;
        // show the section line only if it fits
        if (c != null && fixed + segH + 8 > bottom - top) { c = null; segH = 0; }
        var nGaps = (c != null) ? 3 : 2;
        var gap = fitGap(top, bottom, fixed + segH, nGaps, S(10));
        var total = fixed + segH + gap * nGaps;
        var y = startY(top, bottom, total);

        var ms = (info != null && info.timerTime != null) ? info.timerTime : 0;
        text(dc, _cx, y + _bh / 2, bigFont(), fmtDuration(ms), Pal.TEXT, JC);
        y += _bh + gap;

        var alt = (info != null && info.altitude != null) ? info.altitude.toNumber().format("%d") : "--";
        var asc = (info != null && info.totalAscent != null) ? info.totalAscent.format("%d") : "--";
        var cx1 = colX(y, pairH());
        pairW(dc, _cx - cx1, y, L.t(Rez.Strings.Altitude), alt + " m", Pal.TEXT, cx1 * 2 - S(8));
        pairW(dc, _cx + cx1, y, L.t(Rez.Strings.Ascent), "+" + asc + " m", Pal.TEXT, cx1 * 2 - S(8));
        y += pairH() + gap;

        var vs = m.vertSpeed;
        var vsTxt = (vs >= 0 ? "+" : "") + vs.format("%.1f");
        var hr = (info != null && info.currentHeartRate != null) ? info.currentHeartRate.format("%d") : "--";
        var cx2 = colX(y, pairH());
        pairW(dc, _cx - cx2, y, "m/min", vsTxt, vs > 0.5 ? Pal.ACCENT : Pal.TEXT, cx2 * 2 - S(8));
        pairW(dc, _cx + cx2, y, L.t(Rez.Strings.HeartRate), hr, Pal.TEXT, cx2 * 2 - S(8));
        y += pairH();

        if (c != null) {
            y += gap;
            var sec = c as Section;
            var hw3 = halfChord(y + _th, S(20));
            text(dc, _cx, y + _th / 2, _fT,
                fit(dc, fmtDuration(sec.durationMs) + " · "
                    + (sec.type == SEG_FERRATA ? sec.gradeText() : "+" + sec.ascent.format("%d") + " m"), _fT, hw3 * 2),
                sec.type == SEG_FERRATA ? Pal.ACCENT : Pal.SEC, JC);
        }
    }

    // ---------- Sections ----------

    function drawSections(dc, m, top, bottom) {
        var y = top + S(4);
        text(dc, _cx, y + _lh / 2, _fL, L.t(Rez.Strings.HdrSections), Pal.SEC, JC);
        y += _lh + S(10);

        var rowH = _lh + S(12);
        var all = m.allSections();
        for (var i = all.size() - 1; i >= 0; i--) {
            if (y + rowH > bottom) { break; }
            var s = all[i] as Section;
            var isF = s.type == SEG_FERRATA;
            var isCur = (i == all.size() - 1) && m.current != null;
            var yc = y + rowH / 2;
            var hw = halfChord(yc, S(26));
            if (hw < _r / 2) { break; }

            dc.setColor(isF ? Pal.ACCENT : Pal.DIM, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(_cx - hw + S(5), yc, S(5));

            var timeStr = fmtDuration(s.durationMs);
            var timeW = dc.getTextWidthInPixels(timeStr, _fL);
            text(dc, _cx + hw, yc, _fL, timeStr, Pal.TEXT, JR);

            var g = s.gradeText();
            var gW = (g.length() > 0) ? dc.getTextWidthInPixels(g, _fL) : 0;
            var gX = _cx + hw - timeW - S(14) - gW;
            if (g.length() > 0) { text(dc, gX, yc, _fL, g, Pal.ACCENT, JL); }

            var nm = isF ? ((s.name != null && s.name.length() > 0) ? s.name : "Ferrata") : L.t(Rez.Strings.Transfer);
            if (isF && s.variant != null && s.variant.length() > 0) { nm = s.variant; }
            var nameX = _cx - hw + S(18);
            var nameW = gX - nameX - S(10);
            text(dc, nameX, yc, _fL, fit(dc, nm, _fL, nameW), (isCur || isF) ? Pal.TEXT : Pal.SEC, JL);

            y += rowH;
        }
    }

    // ---------- Summary after save ----------

    function drawSummary(dc, m, top, bottom) {
        var sum = m.summary();
        var tot = sum[:ferrataMs] + sum[:transferMs];
        var asc = 0;
        var all = m.allSections();
        for (var i = 0; i < all.size(); i++) { asc += (all[i] as Section).ascent; }

        var showHint = true;
        var fixed = pairH() * 3 + _lh * 2 + S(8);
        if (fixed + 6 > bottom - top) { showHint = false; fixed = pairH() * 3 + _lh; }
        var gap = fitGap(top, bottom, fixed, 3, S(12));
        var total = fixed + gap * 3;
        var y = startY(top, bottom, total);

        pair(dc, _cx, y, L.t(Rez.Strings.Total), fmtDuration(tot), Pal.TEXT);
        y += pairH() + gap;
        var c1 = colX(y, pairH());
        pairW(dc, _cx - c1, y, L.t(Rez.Strings.OnFerratas), fmtDuration(sum[:ferrataMs]), Pal.ACCENT, c1 * 2 - S(8));
        pairW(dc, _cx + c1, y, L.t(Rez.Strings.Transfers), fmtDuration(sum[:transferMs]), Pal.TEXT, c1 * 2 - S(8));
        y += pairH() + gap;
        var c2 = colX(y, pairH());
        pairW(dc, _cx - c2, y, L.t(Rez.Strings.Ascent), "+" + asc.format("%d") + " m", Pal.TEXT, c2 * 2 - S(8));
        pairW(dc, _cx + c2, y, L.t(Rez.Strings.Hardest), sum[:hardest] >= 0 ? Grades.name(sum[:hardest]) : "–", Pal.ACCENT, c2 * 2 - S(8));
        y += pairH() + gap;

        var nF = sum[:ferratas];
        var word = (nF == 1) ? " " + L.t(Rez.Strings.CountOne) : ((nF >= 2 && nF <= 4) ? " " + L.t(Rez.Strings.CountFew) : " " + L.t(Rez.Strings.CountMany));
        text(dc, _cx, y + _lh / 2, _fL, nF.format("%d") + word, Pal.TEXT, JC);
        y += _lh + S(8);
        if (showHint) { text(dc, _cx, y + _lh / 2, _fL, L.t(Rez.Strings.HintNewDay), Pal.SEC, JC); }
    }

    // ---------- Safety ----------

    function drawSafety(dc, m, top, bottom) {
        var sunTxt = "--:--";
        var leftTxt = "";
        var sunCol = Pal.TEXT;
        if (m.sunset != null) {
            var t = Gregorian.info(m.sunset, Time.FORMAT_SHORT);
            sunTxt = t.hour.format("%d") + ":" + t.min.format("%02d");
            var left = m.minutesToSunset();
            if (left != null && left > 0) {
                leftTxt = (L.t(Rez.Strings.SunsetInPrefix) + " ") + (left / 60).format("%d") + " h " + (left % 60).format("%02d") + " min";
                if (left <= 60) { sunCol = Pal.ACCENT; }
            } else if (left != null) {
                leftTxt = L.t(Rez.Strings.AfterSunset);
                sunCol = Pal.RED;
            }
        }

        var pTxt = L.t(Rez.Strings.Measuring);
        var pCol = Pal.SEC;
        if (m.pressureDrop != null) {
            var d = m.pressureDrop;
            pTxt = (d > 0 ? "-" : "+") + d.abs().format("%.1f") + " hPa/h";
            pCol = (d >= 2.0) ? Pal.RED : ((d >= 1.0) ? Pal.ACCENT : Pal.TEXT);
        }
        var bat = System.getSystemStats().battery;

        // mountain rescue block only if it fits
        var showHs = true;
        var fixed = pairH() + S(2) + _lh + (_lh + S(2) + _th) + _vh + S(4) + _lh + S(2) + _th;
        if (fixed + 4 > bottom - top) { showHs = false; fixed = pairH() + S(2) + _lh + (_lh + S(2) + _th) + _vh; }
        var gap = fitGap(top, bottom, fixed, 2, S(12));
        var total = fixed + gap * 2;
        var y = startY(top, bottom, total);

        pair(dc, _cx, y, L.t(Rez.Strings.Sunset), sunTxt, sunCol);
        y += pairH() + S(2);
        text(dc, _cx, y + _lh / 2, _fL, leftTxt, Pal.SEC, JC);
        y += _lh + gap;

        var c3 = colX(y, _lh + S(2) + _th);
        var w3 = c3 * 2 - S(8);
        text(dc, _cx - c3, y + _lh / 2, _fL, L.t(Rez.Strings.Pressure), Pal.SEC, JC);
        text(dc, _cx + c3, y + _lh / 2, _fL, L.t(Rez.Strings.Battery), Pal.SEC, JC);
        y += _lh + S(2);
        text(dc, _cx - c3, y + _th / 2, _fT, fit(dc, pTxt, _fT, w3), pCol, JC);
        text(dc, _cx + c3, y + _th / 2, _fT, bat.format("%d") + " %", bat <= 20 ? Pal.RED : Pal.TEXT, JC);
        y += _th + gap;

        text(dc, _cx, y + _vh / 2, _fV, "112", Pal.RED, JC);
        if (!showHs) { return; }
        y += _vh + S(4);
        text(dc, _cx, y + _lh / 2, _fL, L.t(Rez.Strings.MountainRescue), Pal.TEXT, JC);
        y += _lh + S(2);
        text(dc, _cx, y + _th / 2, _fT, "+420 1210", Pal.TEXT, JC);
    }

    // ---------- Helpers ----------

    function fmtDuration(ms) {
        var s = (ms / 1000).toNumber();
        var h = s / 3600;
        var mi = (s % 3600) / 60;
        var se = s % 60;
        if (h > 0) {
            return h.format("%d") + ":" + mi.format("%02d") + ":" + se.format("%02d");
        }
        return mi.format("%d") + ":" + se.format("%02d");
    }
}
