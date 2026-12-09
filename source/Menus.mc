import Toybox.Lang;
import Toybox.WatchUi;

// Section picker flow: type -> ferrata -> variant / grade
var gMenuDepth = 0;
var gMenuStart = false;      // true = first section after START, false = LAP

function pushMenu(menu, delegate) {
    gMenuDepth += 1;
    WatchUi.pushView(menu, delegate, WatchUi.SLIDE_LEFT);
}

function closeMenus() {
    for (var i = 0; i < gMenuDepth; i++) { WatchUi.popView(WatchUi.SLIDE_RIGHT); }
    gMenuDepth = 0;
}

function finishSegment(seg) {
    var m = gModel as FerrataModel;
    closeMenus();
    if (gMenuStart) { m.startWith(seg); } else { m.beginSection(seg); m.vibe(2); }
    WatchUi.requestUpdate();
}

function cancelSegment() {
    (gModel as FerrataModel).pendingStart = null;
}

function fmtKm(m) {
    if (m < 1000) { return (m / 10).toNumber() * 10 + " m"; }
    if (m < 100000) { return (m / 1000.0).format("%.1f") + " km"; }
    return (m / 1000).toNumber() + " km";
}

// ---------- 1. Section type ----------

function openSegmentTypeMenu(isStart) {
    gMenuStart = isStart;
    gMenuDepth = 0;
    var m = gModel as FerrataModel;
    var menu = new WatchUi.Menu2({ :title => isStart ? L.t(Rez.Strings.StStart) : L.t(Rez.Strings.StNextSection) });
    menu.addItem(new WatchUi.MenuItem("Ferrata", L.t(Rez.Strings.MiFerrataSub), 1, null));
    menu.addItem(new WatchUi.MenuItem(L.t(Rez.Strings.Transfer), L.t(Rez.Strings.MiTransferSub), 2, null));
    var c = m.current;
    if (!isStart && c != null && (c as Section).type == SEG_FERRATA) {
        menu.addItem(new WatchUi.MenuItem(L.t(Rez.Strings.MiNextPart), (c as Section).title(), 3, null));
    }
    pushMenu(menu, new SegmentTypeDelegate());
}

class SegmentTypeDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() { Menu2InputDelegate.initialize(); }

    function onSelect(item) {
        var id = item.getId();
        var m = gModel as FerrataModel;
        if (id == 1) {
            openFerrataPicker();
        } else if (id == 2) {
            finishSegment(new Section(0, SEG_TRANSFER));
        } else if (id == 3) {
            var c = m.current as Section;
            if (c.dbIndex >= 0 && m.db.variants(c.dbIndex).size() > 1) {
                openVariantMenu(c.dbIndex);
            } else {
                openGradeMenu(c.name, "");
            }
        }
    }

    function onBack() {
        cancelSegment();
        closeMenus();
    }
}

// ---------- 2. Ferrata from the database ----------

function openFerrataPicker() {
    var m = gModel as FerrataModel;
    var menu = new WatchUi.Menu2({ :title => "Ferrata" });
    var pos = m.position();
    if (pos != null) {
        var near = m.db.nearest(pos[0], pos[1], 8);
        for (var i = 0; i < near.size(); i++) {
            var n = near[i] as Array;
            var r = m.db.gradeRange(n[0]);
            menu.addItem(new WatchUi.MenuItem(m.db.get(n[0])["n"] as String,
                fmtKm(n[1]) + " · " + Grades.range(r[0], r[1]), n[0], null));
        }
    } else {
        for (var j = 0; j < m.db.items.size(); j++) {
            var r2 = m.db.gradeRange(j);
            menu.addItem(new WatchUi.MenuItem(m.db.get(j)["n"] as String,
                Grades.range(r2[0], r2[1]), j, null));
        }
    }
    menu.addItem(new WatchUi.MenuItem(L.t(Rez.Strings.MiOtherFerrata), L.t(Rez.Strings.MiOtherFerrataSub), -1, null));
    pushMenu(menu, new FerrataPickerDelegate());
}

class FerrataPickerDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() { Menu2InputDelegate.initialize(); }

    function onSelect(item) {
        var id = item.getId() as Number;
        var m = gModel as FerrataModel;
        if (id < 0) {
            openGradeMenu("", "");
            return;
        }
        var vs = m.db.variants(id);
        if (vs.size() > 1) {
            openVariantMenu(id);
        } else {
            var v = vs[0] as Array;
            finishSegment(makeFerrata(id, v[0], v[1], v[2]));
        }
    }

    function onBack() {
        gMenuDepth -= 1;
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

function makeFerrata(dbIndex, variant, lo, hi) {
    var m = gModel as FerrataModel;
    var s = new Section(0, SEG_FERRATA);
    s.dbIndex = dbIndex;
    s.name = m.db.get(dbIndex)["n"] as String;
    s.variant = variant;
    s.gradeLo = lo;
    s.gradeHi = hi;
    return s;
}

// ---------- 3. Variant ----------

var gVariantFerrata = -1;

function openVariantMenu(dbIndex) {
    var m = gModel as FerrataModel;
    gVariantFerrata = dbIndex;
    var menu = new WatchUi.Menu2({ :title => m.db.get(dbIndex)["n"] as String });
    var vs = m.db.variants(dbIndex);
    for (var i = 0; i < vs.size(); i++) {
        var v = vs[i] as Array;
        var label = ((v[0] as String).length() > 0) ? v[0] as String : L.t(Rez.Strings.MiMainRoute);
        menu.addItem(new WatchUi.MenuItem(label, Grades.range(v[1], v[2]), i, null));
    }
    var r = m.db.gradeRange(dbIndex);
    menu.addItem(new WatchUi.MenuItem(L.t(Rez.Strings.MiUnsureVariant), Grades.range(r[0], r[1]), -1, null));
    pushMenu(menu, new VariantDelegate());
}

class VariantDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() { Menu2InputDelegate.initialize(); }

    function onSelect(item) {
        var id = item.getId() as Number;
        var m = gModel as FerrataModel;
        if (id < 0) {
            var r = m.db.gradeRange(gVariantFerrata);
            finishSegment(makeFerrata(gVariantFerrata, "", r[0], r[1]));
        } else {
            var v = m.db.variants(gVariantFerrata)[id] as Array;
            var label = ((v[0] as String).length() > 0) ? v[0] as String : "";
            finishSegment(makeFerrata(gVariantFerrata, label, v[1], v[2]));
        }
    }

    function onBack() {
        gMenuDepth -= 1;
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

// ---------- 4. Manual grade ----------

var gGradeName = "";
var gGradeVariant = "";

function openGradeMenu(name, variant) {
    gGradeName = name;
    gGradeVariant = variant;
    var menu = new WatchUi.Menu2({ :title => L.t(Rez.Strings.MiGrade) });
    for (var i = 0; i < Grades.SCHALL.size(); i++) {
        menu.addItem(new WatchUi.MenuItem(Grades.name(i), null, i, null));
    }
    menu.addItem(new WatchUi.MenuItem(L.t(Rez.Strings.MiDontKnow), null, -1, null));
    pushMenu(menu, new GradeDelegate());
}

class GradeDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() { Menu2InputDelegate.initialize(); }

    function onSelect(item) {
        var g = item.getId() as Number;
        var s = new Section(0, SEG_FERRATA);
        s.name = gGradeName;
        s.variant = gGradeVariant;
        s.gradeLo = g;
        s.gradeHi = g;
        finishSegment(s);
    }

    function onBack() {
        gMenuDepth -= 1;
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}
