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

    // BACK/LAP: při záznamu konec úseku a výběr dalšího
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

    // MENU (dlouze UP): nastavení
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
    var menu = new WatchUi.Menu2({ :title => "Pauza" });
    menu.addItem(new WatchUi.MenuItem("Pokračovat", null, :resume, null));
    menu.addItem(new WatchUi.MenuItem("Uložit", null, :save, null));
    menu.addItem(new WatchUi.MenuItem("Stupnice", Grades.useHusler() ? "K1–K6" : "A–F", :scale, null));
    menu.addItem(new WatchUi.MenuItem("Zahodit", null, :discard, null));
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
            WatchUi.pushView(new WatchUi.Confirmation("Opravdu zahodit?"),
                new DiscardConfirmDelegate(), WatchUi.SLIDE_UP);
        }
    }

    function onBack() {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}

function openSettingsMenu() {
    var m = gModel as FerrataModel;
    var menu = new WatchUi.Menu2({ :title => "Nastavení" });
    menu.addItem(new WatchUi.MenuItem("Stupnice", Grades.useHusler() ? "K1–K6" : "A–F", :scale, null));
    var sub = Grades.sportLabel();
    if (m.session != null) { sub = sub + " (od příště)"; }
    menu.addItem(new WatchUi.MenuItem("Typ aktivity", sub, :sport, null));
    menu.addItem(new WatchUi.MenuItem("Data ferrat", "© OpenStreetMap", :about, null));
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
            if (m.session != null) { sub = sub + " (od příště)"; }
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
