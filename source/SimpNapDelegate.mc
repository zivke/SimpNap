import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// Touchscreen watches with no physical select button: a tap stands in for
// START (see SimpNapDelegate.onTap).
function isTouchScreen() as Boolean {
  return System.getDeviceSettings().isTouchScreen;
}

// Buttons, by state:
//
//            UP          DOWN        START        BACK
//   READY    +nap        -nap        start nap    leave app
//   WAITING  -           -           -            cancel nap (twice)
//   ASLEEP   -           -           -            cancel nap (twice)
//   ALARM    dismiss     dismiss     dismiss      dismiss
//
// START does nothing mid-nap on purpose: lying on the watch is the likeliest
// accidental press, and it must not silently cancel the alarm. BACK is the
// one deliberate way out, and even it needs a second press within 3 s (see
// NapLogic.requestCancel). Up/down are swallowed mid-nap for the same reason.
class SimpNapDelegate extends WatchUi.BehaviorDelegate {
  private var _data as NapData;
  private var _session as NapSession;

  function initialize(data as NapData, session as NapSession) {
    BehaviorDelegate.initialize();
    _data = data;
    _session = session;
  }

  function onPreviousPage() as Boolean {
    return step(1);
  }

  function onNextPage() as Boolean {
    return step(-1);
  }

  function onSelect() as Boolean {
    var state = _session.getState();
    if (state == STATE_READY) {
      _session.start();
    } else if (state == STATE_ALARM) {
      _session.stop();
    }
    WatchUi.requestUpdate();
    return true;
  }

  function onBack() as Boolean {
    var state = _session.getState();
    if (state == STATE_READY) {
      return false; // leave the app
    }
    if (state == STATE_ALARM) {
      _session.stop();
    } else {
      _session.requestCancel();
    }
    WatchUi.requestUpdate();
    return true;
  }

  // No menu in this app: swallow the menu button so it doesn't do anything
  // surprising.
  function onMenu() as Boolean {
    return true;
  }

  function onTap(clickEvent as WatchUi.ClickEvent) as Boolean {
    if (!isTouchScreen()) {
      return false;
    }
    return onSelect();
  }

  private function step(direction as Number) as Boolean {
    var state = _session.getState();
    if (state == STATE_READY) {
      _data.stepNapMinutes(direction);
    } else if (state == STATE_ALARM) {
      _session.stop();
    }
    WatchUi.requestUpdate();
    return true;
  }
}
