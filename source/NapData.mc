import Toybox.Application.Storage;
import Toybox.Lang;

// The one user setting (nap length) plus the small pure helpers the session
// and view share. No WatchUi / Sensor here, so source-test can reach all of
// it; Storage is touched only by persist() / restore().

const STORAGE_NAP_MINUTES = "napMinutes";

const NAP_MIN_MINUTES = 10;   // shortest nap: must exceed the onset backdate
const NAP_MAX_MINUTES = 90;   // one full sleep cycle
const NAP_DEFAULT_MINUTES = 20;
const NAP_FINE_LIMIT = 30;    // 1-min steps up to here, 5-min steps above

// Up/down on the ready screen. 1-minute steps through the usual power-nap
// range, 5-minute steps beyond it, clamped (no wrap: 90 -> 10 on one stray
// press would be a nasty surprise).
function napStep(minutes as Number, direction as Number) as Number {
  var next = (direction > 0)
    ? minutes + (minutes < NAP_FINE_LIMIT ? 1 : 5)
    : minutes - (minutes > NAP_FINE_LIMIT ? 5 : 1);
  if (next < NAP_MIN_MINUTES) {
    return NAP_MIN_MINUTES;
  }
  if (next > NAP_MAX_MINUTES) {
    return NAP_MAX_MINUTES;
  }
  return next;
}

// Seconds from the moment sleep is detected to the alarm. Sleep onset was
// ONSET_BACKDATE_SECONDS before detection (see SleepDetector.mc), so that
// much of the nap has already happened.
function wakeDelaySeconds(napMinutes as Number) as Number {
  var delay = napMinutes * 60 - ONSET_BACKDATE_SECONDS;
  return delay < 0 ? 0 : delay;
}

// Whole minutes left, rounded up: the countdown shows "15" from 15:00 down
// to 14:01, and "1" for the last minute. Whole minutes mean one redraw a
// minute instead of sixty while you sleep.
function minutesLeft(seconds as Number) as Number {
  return seconds <= 0 ? 0 : (seconds + 59) / 60;
}

// Gentle wake-up: one soft double pulse every ALARM_PULSE_SECONDS, getting
// stronger each time, then holding at full strength until dismissed or
// ALARM_MAX_SECONDS run out.
const ALARM_PULSE_SECONDS = 10;
const ALARM_MAX_SECONDS = 300;

function alarmStrength(pulse as Number) as Number {
  // Starts at 30%: a 10% buzz barely registers on an Instinct even awake.
  var steps = [30, 50, 75, 100] as Array<Number>;
  return pulse < steps.size() ? steps[pulse] : 100;
}

// Mean of one axis of a sensor batch (milli-g); 0 for an empty batch.
function meanOf(samples as Array<Number>) as Number {
  var n = samples.size();
  if (n == 0) {
    return 0;
  }
  var sum = 0;
  for (var i = 0; i < n; i++) {
    sum += samples[i];
  }
  return sum / n;
}

// Per-second movement score: how far the mean acceleration vector moved
// since the previous second, summed over x/y/z (milli-g). Averaging each
// one-second batch first cancels most sensor noise; any real wrist movement
// (rolling over, scratching, lifting the arm) shifts the mean by far more.
function accelMovement(previous as Array<Number>, current as Array<Number>) as Number {
  return (current[0] - previous[0]).abs()
    + (current[1] - previous[1]).abs()
    + (current[2] - previous[2]).abs();
}

class NapData {
  private var _napMinutes as Number = NAP_DEFAULT_MINUTES;

  function initialize() {
  }

  function getNapMinutes() as Number {
    return _napMinutes;
  }

  function stepNapMinutes(direction as Number) as Void {
    _napMinutes = napStep(_napMinutes, direction);
  }

  // Called only from SimpNapApp.onStop, like SimpScore: no flash write on
  // the button-press path.
  function persist() as Void {
    Storage.setValue(STORAGE_NAP_MINUTES, _napMinutes);
  }

  function restore() as Void {
    var minutes = Storage.getValue(STORAGE_NAP_MINUTES);
    if (minutes instanceof Number && minutes >= NAP_MIN_MINUTES && minutes <= NAP_MAX_MINUTES) {
      _napMinutes = minutes;
    }
  }
}
