import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class SimpNapApp extends Application.AppBase {
  private var _data as NapData;
  private var _session as NapSession;

  function initialize() {
    AppBase.initialize();

    _data = new NapData();
    _session = new NapSession(_data);
  }

  function onStart(state as Dictionary?) as Void {
    _data.restore();
  }

  // Leaving the app ends any nap in progress (sensors off, timer off) and
  // saves the nap length — the only write to Storage.
  function onStop(state as Dictionary?) as Void {
    _session.stop();
    _data.persist();
  }

  function getInitialView() as [Views] or [Views, InputDelegates] {
    return [new SimpNapView(_data, _session), new SimpNapDelegate(_data, _session)];
  }
}

function getApp() as SimpNapApp {
  return Application.getApp() as SimpNapApp;
}
