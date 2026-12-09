import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// The physical sub-screen (Instinct family), or null. `has`-guarded:
// getSubscreen() is API 3.2.7, this app's minimum is 3.2.0.
// Since SDK 9, x and y are declared nullable: a box without a position is
// treated as no sub-screen at all.
function subscreen() as Graphics.BoundingBox? {
  if (!(WatchUi has :getSubscreen)) {
    return null;
  }
  var sub = WatchUi.getSubscreen();
  return (sub != null && sub.x != null && sub.y != null) ? sub : null;
}

// The single screen, drawn in code for every shape (percentages, plus the
// sub-screen rectangle the system reports), in SimpScore's Instinct look:
// a black clock band on top and the sub-screen circle filled black.
//
//   READY     NAP / 20 / min          sub-screen: start arrow (next to START)
//   WAITING   WAITING / 20 / min      sub-screen: live heart rate
//   ASLEEP    ASLEEP / 15 / min (minutes left)   sub-screen: Zz
//   ALARM     WAKE UP / any button
//
// After one BACK press during a nap the caption reads CANCEL? and the
// bottom line asks for a second press, for 3 seconds.
//
// Watches without a sub-screen show the heart rate on the bottom line
// instead ("min / 62 bpm"). AMOLED watches (burn-in protection) get the colours inverted so
// the screen isn't a white light in a dark room.
class SimpNapView extends WatchUi.View {
  private var _data as NapData;
  private var _session as NapSession;
  private var _clockTimer as Timer.Timer? = null;

  function initialize(data as NapData, session as NapSession) {
    View.initialize();
    _data = data;
    _session = session;
  }

  function onShow() as Void {
    // Redraws for the clock band, once a minute right after the minute
    // turns. NapSession redraws on its own whenever the nap's part of the
    // screen changes.
    _clockTimer = new Timer.Timer();
    scheduleClockTick();

    // Hybrid analog-digital watches (Instinct Crossover and siblings): park
    // the physical hands while the app is up (same as SimpScore).
    if (self has :setClockHandPosition) {
      setClockHandPosition({ :clockState => WatchUi.ANALOG_CLOCK_STATE_RESTING });
    }
  }

  function onHide() as Void {
    var timer = _clockTimer;
    if (timer != null) {
      timer.stop();
      _clockTimer = null;
    }
    if (self has :setClockHandPosition) {
      setClockHandPosition({ :clockState => WatchUi.ANALOG_CLOCK_STATE_SYSTEM_TIME });
    }
  }

  function onClockTick() as Void {
    WatchUi.requestUpdate();
    scheduleClockTick();
  }

  // One-shot, re-armed each time: lands just after the next minute change
  // so the clock is never more than a moment stale, at one redraw a minute.
  private function scheduleClockTick() as Void {
    var timer = _clockTimer;
    if (timer != null) {
      var sec = System.getClockTime().sec;
      timer.start(method(:onClockTick), (60 - sec) * 1000 + 100, false);
    }
  }

  function onUpdate(dc as Dc) as Void {
    var dark = System.getDeviceSettings().requiresBurnInProtection;
    var fg = dark ? Graphics.COLOR_WHITE : Graphics.COLOR_BLACK;
    var bg = dark ? Graphics.COLOR_BLACK : Graphics.COLOR_WHITE;

    var w = dc.getWidth();
    var h = dc.getHeight();
    var sub = subscreen();
    var centre = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;

    dc.setColor(fg, bg);
    dc.clear();

    // Clock band and sub-screen circle.
    var bandHeight = h * 15 / 100;
    dc.setColor(fg, Graphics.COLOR_TRANSPARENT);
    dc.fillRectangle(0, 0, w, bandHeight);
    var subX = 0;
    var subY = 0;
    if (sub != null) {
      // subscreen() only returns boxes with a position.
      subX = (sub.x as Number) + sub.width / 2;
      subY = (sub.y as Number) + sub.height / 2;
      dc.fillCircle(subX, subY, sub.width / 2 + 4);
    }
    dc.setColor(bg, Graphics.COLOR_TRANSPARENT);
    dc.drawText(sub != null ? w * 45 / 100 : w / 2, bandHeight / 2,
      Graphics.FONT_XTINY, clockText(), centre);

    // Hybrid watches have a fixed physical hand hub dead centre: keep the
    // big text below it (SimpScore learned this on instinctcrossover).
    var hybrid = self has :setClockHandPosition;
    var captionY = h * 40 / 100;
    var mainY = hybrid ? h * 70 / 100 : h * 63 / 100;
    var footY = h * 88 / 100;

    var caption = null;
    var main = "";
    var mainFont = Graphics.FONT_NUMBER_HOT;
    var foot = null;
    var subText = null;

    var state = _session.getState();
    if (state == STATE_READY) {
      caption = str(Rez.Strings.label_nap);
      main = _data.getNapMinutes().toString();
      mainFont = Graphics.FONT_NUMBER_THAI_HOT;
      foot = str(Rez.Strings.label_min);
    } else if (state == STATE_WAITING) {
      // Same "20 / min" as the ready screen: m:ss is reserved for a
      // countdown that is actually running, so this can't look stuck.
      caption = str(Rez.Strings.label_waiting);
      main = _data.getNapMinutes().toString();
      mainFont = Graphics.FONT_NUMBER_THAI_HOT;
      // Plain ifs rather than a ternary over `hr == null || ...`: Strict
      // type checking narrows nullables reliably only in if statements.
      var hr = _session.getHeartRate();
      var hrText = str(Rez.Strings.hr_none);
      if (hr != null && hr > 0) {
        hrText = hr.toString();
      }
      if (sub != null) {
        subText = hrText;
        foot = str(Rez.Strings.label_min);
      } else {
        foot = str(Rez.Strings.label_min) + " / " + hrText + " " + str(Rez.Strings.label_bpm);
      }
    } else if (state == STATE_ASLEEP) {
      caption = str(Rez.Strings.label_asleep);
      main = minutesLeft(_session.getRemainingSeconds()).toString();
      mainFont = Graphics.FONT_NUMBER_THAI_HOT;
      foot = str(Rez.Strings.label_min);
      subText = str(Rez.Strings.label_zz);
    } else {
      main = str(Rez.Strings.label_wake_up);
      mainFont = Graphics.FONT_LARGE;
      foot = str(Rez.Strings.label_any_button);
    }

    // First BACK press during a nap: ask for the second one.
    if ((state == STATE_WAITING || state == STATE_ASLEEP) && _session.isCancelArmed()) {
      caption = str(Rez.Strings.label_cancel);
      foot = str(Rez.Strings.label_back_again);
    }

    dc.setColor(fg, Graphics.COLOR_TRANSPARENT);
    if (caption != null) {
      dc.drawText(w / 2, captionY, Graphics.FONT_TINY, caption, centre);
    }
    dc.drawText(w / 2, mainY, mainFont, main, centre);
    // On hybrids the lowered main text takes the bottom line's space.
    if (foot != null && !hybrid) {
      dc.drawText(w / 2, footY, Graphics.FONT_XTINY, foot, centre);
    }

    if (sub != null) {
      dc.setColor(bg, Graphics.COLOR_TRANSPARENT);
      if (subText != null) {
        dc.drawText(subX, subY, Graphics.FONT_SMALL, subText, centre);
      } else if (state == STATE_READY) {
        // Start arrow, right next to the START button.
        var r = sub.width / 5;
        dc.fillPolygon([
          [subX - r / 2, subY - r],
          [subX - r / 2, subY + r],
          [subX + r, subY],
        ] as Array<Graphics.Point2D>);
      }
    }
  }

  private function str(id as ResourceId) as String {
    return WatchUi.loadResource(id) as String;
  }

  // hh:mm, following the watch's 12/24-hour setting.
  private function clockText() as String {
    var now = System.getClockTime();
    var hour = now.hour;
    if (!System.getDeviceSettings().is24Hour) {
      hour = hour % 12;
      if (hour == 0) {
        hour = 12;
      }
      return Lang.format("$1$:$2$", [hour, now.min.format("%02d")]);
    }
    return Lang.format("$1$:$2$", [hour.format("%02d"), now.min.format("%02d")]);
  }
}
