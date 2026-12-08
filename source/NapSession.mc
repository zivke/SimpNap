import Toybox.Attention;
import Toybox.Lang;
import Toybox.Sensor;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// Accelerometer rate for the movement score. 10 Hz is plenty for gross wrist
// movement and every supported watch offers it.
const ACCEL_SAMPLE_RATE = 10;

// One nap, start to finish:
//
//   READY --start--> WAITING --sleep detected--> ASLEEP --countdown 0--> ALARM
//     ^                 |                          |                       |
//     +----- back ------+---------- back ----------+------ any button -----+
//
// Owns the only 1-second timer and all sensor access. Sensors run only while
// WAITING: once asleep, the countdown needs nothing but the clock, so the
// heart-rate and accelerometer are switched off to save battery.
enum NapState {
  STATE_READY,
  STATE_WAITING,
  STATE_ASLEEP,
  STATE_ALARM,
}

class NapSession {
  private var _data as NapData;
  private var _state as NapState = STATE_READY;
  private var _detector as SleepDetector;
  private var _timer as Timer.Timer? = null;

  private var _heartRate as Number? = null;
  private var _movement as Number = 0;            // max since last tick
  private var _lastAccel as Array<Number>? = null; // previous batch's mean x/y/z

  private var _wakeAtMs as Number = 0;            // System.getTimer() deadline
  private var _alarmSeconds as Number = 0;

  function initialize(data as NapData) {
    _data = data;
    _detector = new SleepDetector();
  }

  function getState() as NapState {
    return _state;
  }

  function getHeartRate() as Number? {
    return _heartRate;
  }

  // Seconds left until the alarm while ASLEEP.
  function getRemainingSeconds() as Number {
    var ms = _wakeAtMs - System.getTimer();
    return ms <= 0 ? 0 : (ms + 999) / 1000;
  }

  function start() as Void {
    _detector = new SleepDetector();
    _heartRate = null;
    _movement = 0;
    _lastAccel = null;
    enableSensors();
    startTimer();
    _state = STATE_WAITING;
  }

  // Back out of a nap, or dismiss the alarm. Always lands on READY.
  function stop() as Void {
    disableSensors();
    stopTimer();
    _state = STATE_READY;
  }

  function onTick() as Void {
    if (_state == STATE_WAITING) {
      var movement = _movement;
      _movement = 0;
      if (_detector.addSecond(movement, _heartRate)) {
        disableSensors();
        _wakeAtMs = System.getTimer() + wakeDelaySeconds(_data.getNapMinutes()) * 1000;
        _state = STATE_ASLEEP;
      }
    }

    // Not an else-if: a zero wake delay goes straight to the alarm.
    if (_state == STATE_ASLEEP && System.getTimer() >= _wakeAtMs) {
      _alarmSeconds = 0;
      _state = STATE_ALARM;
    }

    if (_state == STATE_ALARM) {
      if (_alarmSeconds % ALARM_PULSE_SECONDS == 0) {
        pulse(alarmStrength(_alarmSeconds / ALARM_PULSE_SECONDS));
      }
      _alarmSeconds += 1;
      if (_alarmSeconds >= ALARM_MAX_SECONDS) {
        // Give up buzzing (battery), but stay on the WAKE UP screen.
        stopTimer();
      }
    }

    WatchUi.requestUpdate();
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
    Sensor.setEnabledSensors([Sensor.SENSOR_HEARTRATE] as Array<Sensor.SensorType>);
    Sensor.enableSensorEvents(method(:onSensor));
    if (Sensor has :registerSensorDataListener) {
      Sensor.registerSensorDataListener(method(:onSensorData), {
        :period => 1,
        :accelerometer => {
          :enabled => true,
          :sampleRate => ACCEL_SAMPLE_RATE,
        },
      });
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
