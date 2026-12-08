import Toybox.Attention;
import Toybox.Lang;
import Toybox.Sensor;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// Accelerometer rate for the movement score. 10 Hz is plenty for gross wrist
// movement and every supported watch offers it.
const ACCEL_SAMPLE_RATE = 10;

// Hardware wrapper around NapLogic (the state machine, see NapLogic.mc).
// Owns the only 1-second timer, all sensor access and the vibration motor.
// Sensors run only while WAITING: once asleep, the countdown needs nothing
// but the clock, so the heart-rate and accelerometer are switched off to
// save battery.
class NapSession {
  private var _data as NapData;
  private var _logic as NapLogic;
  private var _timer as Timer.Timer? = null;

  private var _heartRate as Number? = null;
  private var _movement as Number = 0;            // max since last tick
  private var _lastAccel as Array<Number>? = null; // previous batch's mean x/y/z
  private var _shownKey as Number = -1;           // see screenKey()

  function initialize(data as NapData) {
    _data = data;
    _logic = new NapLogic();
  }

  function getState() as NapState {
    return _logic.getState();
  }

  function getHeartRate() as Number? {
    return _heartRate;
  }

  // Seconds left until the alarm while ASLEEP.
  function getRemainingSeconds() as Number {
    return _logic.remainingSeconds(System.getTimer());
  }

  function start() as Void {
    _heartRate = null;
    _movement = 0;
    _lastAccel = null;
    _logic.start(System.getTimer(), _data.getNapMinutes());
    enableSensors();
    startTimer();
    // One short buzz: the nap is on. (You're awake now; nothing buzzes again
    // until the alarm — least of all when sleep is detected.)
    if (Attention has :vibrate) {
      Attention.vibrate([new Attention.VibeProfile(50, 200)] as Array<Attention.VibeProfile>);
    }
  }

  // BACK during a nap: arms on the first press, cancels on the second.
  function requestCancel() as Void {
    if (_logic.requestCancel(System.getTimer())) {
      stop();
    }
  }

  function isCancelArmed() as Boolean {
    return _logic.isCancelArmed(System.getTimer());
  }

  // Back out of a nap, or dismiss the alarm. Always lands on READY.
  function stop() as Void {
    disableSensors();
    stopTimer();
    _logic.stop();
  }

  function onTick() as Void {
    var wasWaiting = _logic.getState() == STATE_WAITING;
    var movement = _movement;
    _movement = 0;

    var strength = _logic.tick(System.getTimer(), movement, _heartRate);

    if (wasWaiting && _logic.getState() != STATE_WAITING) {
      disableSensors();
    }
    if (strength > 0) {
      pulse(strength);
    }
    if (_logic.alarmFinished()) {
      // Give up buzzing (battery), but stay on the WAKE UP screen.
      stopTimer();
    }

    // Redraw only when the nap's part of the screen changed: once a minute
    // while asleep, instead of every second for up to an hour and a half.
    var key = screenKey();
    if (key != _shownKey) {
      _shownKey = key;
      WatchUi.requestUpdate();
    }
  }

  // Everything the view draws from the session, packed into one number:
  // state, the CANCEL? hint, and the one live value per state (heart rate
  // while waiting, minutes left while asleep). The clock band is the view's
  // own business (SimpNapView.scheduleClockTick).
  private function screenKey() as Number {
    var state = _logic.getState();
    var value = 0;
    if (state == STATE_WAITING) {
      var hr = _heartRate;
      value = (hr == null) ? 0 : hr;
    } else if (state == STATE_ASLEEP) {
      value = minutesLeft(getRemainingSeconds());
    }
    return (state as Number) * 100000 + (isCancelArmed() ? 10000 : 0) + value;
  }

  // Heart rate, about once a second.
  function onSensor(info as Sensor.Info) as Void {
    _heartRate = info.heartRate;
  }

  // One-second accelerometer batch -> movement score (see accelMovement()).
  function onSensorData(data as Sensor.SensorData) as Void {
    var accel = data.accelerometerData;
    if (accel == null) {
      return;
    }
    var mean = [meanOf(accel.x), meanOf(accel.y), meanOf(accel.z)] as Array<Number>;
    var previous = _lastAccel;
    if (previous != null) {
      var movement = accelMovement(previous, mean);
      if (movement > _movement) {
        _movement = movement;
      }
    }
    _lastAccel = mean;
  }

  private function enableSensors() as Void {
    // SENSOR_ONBOARD_HEARTRATE is the wrist sensor (API 3.2.0, this app's
    // minimum). SENSOR_HEARTRATE is the external ANT+/Bluetooth strap: kept
    // so a paired strap works too, but not relied on for the wrist reading.
    Sensor.setEnabledSensors([
      Sensor.SENSOR_ONBOARD_HEARTRATE,
      Sensor.SENSOR_HEARTRATE,
    ] as Array<Sensor.SensorType>);
    Sensor.enableSensorEvents(method(:onSensor));
    // Throws if the watch rejects the options (sample rate) or another
    // listener is still registered. Never worth crashing a nap over: without
    // movement data every second reads as still, so detection falls back on
    // the heart-rate dip and the 10-minute rule, and the 30-minute limit
    // still guarantees an alarm.
    if (Sensor has :registerSensorDataListener) {
      try {
        Sensor.registerSensorDataListener(method(:onSensorData), {
          :period => 1,
          :accelerometer => {
            :enabled => true,
            :sampleRate => ACCEL_SAMPLE_RATE,
          },
        });
      } catch (e) {
        // carry on without the accelerometer
        napLog("accel-failed");
      }
    }
  }

  private function disableSensors() as Void {
    if (Sensor has :unregisterSensorDataListener) {
      Sensor.unregisterSensorDataListener();
    }
    Sensor.enableSensorEvents(null);
    Sensor.setEnabledSensors([] as Array<Sensor.SensorType>);
  }

  private function startTimer() as Void {
    stopTimer();
    var timer = new Timer.Timer();
    timer.start(method(:onTick), 1000, true);
    _timer = timer;
  }

  private function stopTimer() as Void {
    var timer = _timer;
    if (timer != null) {
      timer.stop();
      _timer = null;
    }
  }

  // A soft double pulse at the given strength; a tone too once at full
  // strength, if the watch has a speaker/buzzer and tones are switched on.
  private function pulse(strength as Number) as Void {
    if (Attention has :vibrate) {
      Attention.vibrate([
        new Attention.VibeProfile(strength, 400),
        new Attention.VibeProfile(0, 300),
        new Attention.VibeProfile(strength, 400),
      ] as Array<Attention.VibeProfile>);
    }
    if (strength >= 100 && (Attention has :playTone) && System.getDeviceSettings().tonesOn) {
      Attention.playTone(Attention.TONE_ALERT_HI);
    }
  }
}
