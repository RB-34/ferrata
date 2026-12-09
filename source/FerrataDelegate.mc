import Toybox.Lang;
import Toybox.WatchUi;
import Toybox.Graphics;

class FerrataDelegate extends WatchUi.BehaviorDelegate {

    var _view;

    function initialize(view) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    // START/STOP
    function onSelect() {
        var m = gModel as FerrataModel;
        if (m.state == STATE_RECORDING) {
            m.pause();
            openPauseMenu();
        } else if (m.state == STATE_PAUSED) {
            openPauseMenu();
        } else if (m.state == STATE_DONE) {
            m.newDay();
        } else {
            openSegmentTypeMenu(true);
        }
        WatchUi.requestUpdate();
        return true;
    }

    // BACK/LAP: while recording, end the current section and pick the next one
    function onBack() {
        var m = gModel as FerrataModel;
        if (m.state == STATE_RECORDING) {
            m.markLap();
            openSegmentTypeMenu(false);
            return true;
        }
        if (m.state == STATE_PAUSED) {
            openPauseMenu();
            return true;
        }
        if (m.state == STATE_DONE) {
            m.newDay();
            WatchUi.requestUpdate();
            return true;
        }
        return false;
    }

    // MENU (hold UP): settings
    function onMenu() {
        openSettingsMenu();
        return true;
    }

    function onNextPage() {
        _view.page = (_view.page + 1) % PAGES;
        WatchUi.requestUpdate();
        return true;
    }

    function onPreviousPage() {
        _view.page = (_view.page + PAGES - 1) % PAGES;
        WatchUi.requestUpdate();
        return true;
    }
}

function openPauseMenu() {
    var menu = new WatchUi.Menu2({ :title => L.t(Rez.Strings.PauseTitle) });
    menu.addItem(new WatchUi.MenuItem(L.t(Rez.Strings.PauseResume), null, :resume, null));
    menu.addItem(new WatchUi.MenuItem(L.t(Rez.Strings.PauseSave), null, :save, null));
    menu.addItem(new WatchUi.MenuItem(L.t(Rez.Strings.Scale), Grades.useHusler() ? "K1–K6" : "A–F", :scale, null));
    menu.addItem(new WatchUi.MenuItem(L.t(Rez.Strings.Discard), null, :discard, null));
    WatchUi.pushView(menu, new PauseMenuDelegate(), WatchUi.SLIDE_UP);
}

class PauseMenuDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item) {
        var m = gModel as FerrataModel;
        var id = item.getId();
        if (id == :resume) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            m.resume();
        } else if (id == :save) {
            m.save();
            WatchUi.popView(WatchUi.SLIDE_DOWN);
        } else if (id == :scale) {
            Grades.toggleScale();
            item.setSubLabel(Grades.useHusler() ? "K1–K6" : "A–F");
            WatchUi.requestUpdate();
        } else if (id == :discard) {
            WatchUi.pushView(new WatchUi.Confirmation(L.t(Rez.Strings.DiscardConfirm)),
                new DiscardConfirmDelegate(), WatchUi.SLIDE_UP);
        }
    }

    function onBack() {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}

function openSettingsMenu() {
    var m = gModel as FerrataModel;
    var menu = new WatchUi.Menu2({ :title => L.t(Rez.Strings.SettingsTitle) });
    menu.addItem(new WatchUi.MenuItem(L.t(Rez.Strings.Scale), Grades.useHusler() ? "K1–K6" : "A–F", :scale, null));
    var sub = Grades.sportLabel();
    if (m.session != null) { sub = sub + " " + L.t(Rez.Strings.NextTime); }
    menu.addItem(new WatchUi.MenuItem(L.t(Rez.Strings.ActivityType), sub, :sport, null));
    menu.addItem(new WatchUi.MenuItem(L.t(Rez.Strings.FerrataData), "© OpenStreetMap", :about, null));
    WatchUi.pushView(menu, new SettingsMenuDelegate(), WatchUi.SLIDE_UP);
}

class SettingsMenuDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item) {
        var m = gModel as FerrataModel;
        var id = item.getId();
        if (id == :scale) {
            Grades.toggleScale();
            item.setSubLabel(Grades.useHusler() ? "K1–K6" : "A–F");
        } else if (id == :sport) {
            Grades.toggleSport();
            var sub = Grades.sportLabel();
            if (m.session != null) { sub = sub + " " + L.t(Rez.Strings.NextTime); }
            item.setSubLabel(sub);
        }
        WatchUi.requestUpdate();
    }

    function onBack() {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}

class DiscardConfirmDelegate extends WatchUi.ConfirmationDelegate {
    function initialize() {
        ConfirmationDelegate.initialize();
    }

    function onResponse(response) {
        if (response == WatchUi.CONFIRM_YES) {
            (gModel as FerrataModel).discard();
            WatchUi.popView(WatchUi.SLIDE_DOWN);
        }
        return true;
    }
}
