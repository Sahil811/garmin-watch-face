using Toybox.Application;
using Toybox.WatchUi;

// Entry point for the Ultimate Warrior Garmin fr970 watch face.
class WarriorWatchFaceApp extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function onStart(state) {
    }

    function onStop(state) {
    }

    function getInitialView() {
        var view = new WarriorHudView();
        return [ view, new WarriorWatchFaceDelegate(view) ];
    }
}
