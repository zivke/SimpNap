import Toybox.Lang;

// One nap, start to finish:
//
//   READY --start--> WAITING --sleep detected--> ASLEEP --countdown 0--> ALARM
//     ^                 |                          |                       |
//     +----- back ------+---------- back ----------+------ any button -----+
//
// Pure state machine: time comes in as a millisecond counter argument
// (System.getTimer() in the app, made-up numbers in source-test), sensor
// readings as plain numbers. NapSession wraps it with the real timer,
// sensors and vibration motor.
enum NapState {
  STATE_READY,
  STATE_WAITING,
  STATE_ASLEEP,
  STATE_ALARM,
}

// Safety net: if sleep still hasn't been detected this long after START,
// start the countdown anyway. Without it, a restless sleeper who never lies
// still for long enough would never get an alarm at all and could sleep for
// hours. The usual onset backdate still applies (whoever is still lying
// there half an hour later has very likely dozed for at least that long).
const MAX_WAIT_SECONDS = 1800;

// Cancelling a nap takes two BACK presses this close together: one stray
// press (lying on the watch) must not silently kill the alarm.
const CANCEL_CONFIRM_MS = 3000;

// System.getTimer() is a signed 32-bit millisecond counter that wraps to
// negative after about 24.8 days of uptime, and so can a deadline computed
// from it. Comparing the two directly (now >= deadline) then fires at once;
// their difference stays right across the wrap. Every time comparison in
// this file goes through a difference for that reason.
function deadlineReached(nowMs as Number, deadlineMs as Number) as Boolean {
  return nowMs - deadlineMs >= 0;
}

class NapLogic {
  private var _state as NapState = STATE_READY;
  private var _detector as SleepDetector;
  private var _napMinutes as Number = 0;
  private var _startMs as Number = 0;
  private var _wakeAtMs as Number = 0;
  private var _alarmSeconds as Number = 0;
  private var _cancelArmedMs as Number? = null; // first BACK press, if any

  function initialize() {
    _detector = new SleepDetector();
  }

  function getState() as NapState {
    return _state;
  }

  function start(nowMs as Number, napMinutes as Number) as Void {
    _detector = new SleepDetector();
    _napMinutes = napMinutes;
    _startMs = nowMs;
    _cancelArmedMs = null;
    _state = STATE_WAITING;
    napLog("start," + napMinutes.toString());
  }

  // Cancel a nap, or dismiss the alarm.
  function stop() as Void {
    if (_state != STATE_READY) {
      napLog("stop");
    }
    _cancelArmedMs = null;
    _state = STATE_READY;
  }

  // BACK during a nap: the first press only arms the cancel, a second one
  // within CANCEL_CONFIRM_MS cancels. Returns true if the nap was cancelled.
  function requestCancel(nowMs as Number) as Boolean {
    if (isCancelArmed(nowMs)) {
      stop();
      return true;
    }
    _cancelArmedMs = nowMs;
    return false;
  }

  // Waiting for the confirming second BACK press (the view shows a hint).
  function isCancelArmed(nowMs as Number) as Boolean {
    var armedMs = _cancelArmedMs;
    return armedMs != null && nowMs - armedMs < CANCEL_CONFIRM_MS;
  }

  // Called once a second with the latest readings. Returns the vibration
  // strength to pulse right now, 0 for none.
  function tick(nowMs as Number, movement as Number, heartRate as Number?) as Number {
    if (_state == STATE_WAITING) {
      var detected = _detector.addSecond(movement, heartRate);
      if (detected || nowMs - _startMs >= MAX_WAIT_SECONDS * 1000) {
        _wakeAtMs = nowMs + wakeDelaySeconds(_napMinutes) * 1000;
        _state = STATE_ASLEEP;
        napLog(detected ? "asleep,detector" : "asleep,timeout");
      }
    }

    // Not an else-if: a zero wake delay goes straight to the alarm.
    if (_state == STATE_ASLEEP && deadlineReached(nowMs, _wakeAtMs)) {
      _alarmSeconds = 0;
      _state = STATE_ALARM;
      napLog("alarm");
    }

    var strength = 0;
    if (_state == STATE_ALARM && _alarmSeconds < ALARM_MAX_SECONDS) {
      if (_alarmSeconds % ALARM_PULSE_SECONDS == 0) {
        strength = alarmStrength(_alarmSeconds / ALARM_PULSE_SECONDS);
      }
      _alarmSeconds += 1;
    }
    return strength;
  }

  // Seconds left until the alarm while ASLEEP.
  function remainingSeconds(nowMs as Number) as Number {
    var ms = _wakeAtMs - nowMs;
    return ms <= 0 ? 0 : (ms + 999) / 1000;
  }

  // The alarm has buzzed for ALARM_MAX_SECONDS and given up (the screen
  // stays on WAKE UP until dismissed).
  function alarmFinished() as Boolean {
    return _state == STATE_ALARM && _alarmSeconds >= ALARM_MAX_SECONDS;
  }
}
