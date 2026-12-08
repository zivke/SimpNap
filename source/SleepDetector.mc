import Toybox.Lang;

// Sleep-onset detection from wrist movement and heart rate. Pure logic, no
// Sensor / WatchUi / Storage, so source-test can drive it second by second.
//
// The input is one sample per second: a movement score (milli-g, see
// accelMovement() in NapData.mc) and the latest heart rate (null when the
// sensor has no reading). Seconds are grouped into 30-second epochs, the
// standard actigraphy unit:
//
// - an epoch is "still" when at most MAX_MOVING_SECONDS of its seconds moved
//   more than MOVEMENT_THRESHOLD (tolerates a hypnic jerk or a twitch);
// - the heart-rate baseline is the mean over epochs BASELINE_FIRST_EPOCH ..
//   BASELINE_LAST_EPOCH (minutes 1-3: lying down, settled, still awake).
//
// Asleep when either:
// - the last CONFIRM_EPOCHS (5 min) were all still AND their mean heart rate
//   sits at least hrDrop() below the baseline — the HR dip of sleep onset; or
// - STILL_ONLY_EPOCHS (10 min) in a row were still, regardless of heart rate
//   (some people barely dip; also covers a watch with no HR reading at all).
//
// Sleep onset is then taken as the start of the confirming window, i.e.
// ONSET_BACKDATE_SECONDS before the moment of detection — the usual
// actigraphy convention (first epoch of sustained sleep), so the nap
// countdown measures time actually asleep rather than time since we noticed.
//
// All thresholds are starting points chosen from typical wrist-actigraphy
// numbers; tune them against a real Instinct 2 (see NOTES.md).

const EPOCH_SECONDS = 30;
const MOVEMENT_THRESHOLD = 40;   // milli-g, per-second movement score
const MAX_MOVING_SECONDS = 2;    // per epoch, still counts as still
const BASELINE_FIRST_EPOCH = 2;  // skip the first minute (settling in)
const BASELINE_LAST_EPOCH = 5;   // through the end of minute 3
const CONFIRM_EPOCHS = 10;       // 5 min of stillness + HR dip
const STILL_ONLY_EPOCHS = 20;    // 10 min of stillness alone
const ONSET_BACKDATE_SECONDS = 300; // CONFIRM_EPOCHS * EPOCH_SECONDS

// Heart-rate drop below baseline that counts as a sleep-onset dip: 4% of
// baseline, at least 3 bpm (sensor jitter is about that much).
function hrDrop(baseline as Number) as Number {
  var drop = baseline / 25;
  return drop < 3 ? 3 : drop;
}

class SleepDetector {
  private var _second as Number = 0;        // seconds into the open epoch
  private var _epoch as Number = 0;         // epochs closed so far
  private var _movingSeconds as Number = 0; // in the open epoch
  private var _hrSum as Number = 0;         // in the open epoch
  private var _hrCount as Number = 0;
  private var _baselineSum as Number = 0;   // sum of epoch mean HRs
  private var _baselineCount as Number = 0;
  private var _stillRun as Number = 0;      // consecutive still epochs
  // Mean HR of the most recent CONFIRM_EPOCHS epochs, oldest first; 0 = no
  // reading in that epoch.
  private var _recentHr as Array<Number> = [] as Array<Number>;
  private var _asleep as Boolean = false;

  function initialize() {
  }

  function isAsleep() as Boolean {
    return _asleep;
  }

  // Returns true exactly once: on the second sleep is detected. Ignores
  // input after that.
  function addSecond(movement as Number, heartRate as Number?) as Boolean {
    if (_asleep) {
      return false;
    }

    if (movement > MOVEMENT_THRESHOLD) {
      _movingSeconds += 1;
    }
    if (heartRate != null && heartRate > 0) {
      _hrSum += heartRate;
      _hrCount += 1;
    }

    _second += 1;
    if (_second < EPOCH_SECONDS) {
      return false;
    }

    closeEpoch();
    return _asleep;
  }

  private function closeEpoch() as Void {
    var hr = (_hrCount > 0) ? _hrSum / _hrCount : 0;

    if (_epoch >= BASELINE_FIRST_EPOCH && _epoch <= BASELINE_LAST_EPOCH && hr > 0) {
      _baselineSum += hr;
      _baselineCount += 1;
    }

    _stillRun = (_movingSeconds <= MAX_MOVING_SECONDS) ? _stillRun + 1 : 0;

    _recentHr.add(hr);
    if (_recentHr.size() > CONFIRM_EPOCHS) {
      _recentHr = _recentHr.slice(1, null);
    }

    _second = 0;
    _movingSeconds = 0;
    _hrSum = 0;
    _hrCount = 0;
    _epoch += 1;

    _asleep = asleepNow();
  }

  private function asleepNow() as Boolean {
    if (_stillRun >= STILL_ONLY_EPOCHS) {
      return true;
    }
    if (_stillRun < CONFIRM_EPOCHS || _baselineCount == 0) {
      return false;
    }

    // Mean over the confirming window, needing a reading in at least half
    // of its epochs so a flaky sensor can't fake a dip.
    var sum = 0;
    var count = 0;
    for (var i = 0; i < _recentHr.size(); i++) {
      if (_recentHr[i] > 0) {
        sum += _recentHr[i];
        count += 1;
      }
    }
    if (count * 2 < CONFIRM_EPOCHS) {
      return false;
    }

    var baseline = _baselineSum / _baselineCount;
    return sum / count <= baseline - hrDrop(baseline);
  }
}
