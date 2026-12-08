import Toybox.Lang;
import Toybox.Test;

// Unit tests for SleepDetector and the pure helpers in NapData.mc. Compiled
// only through monkey-test.jungle (source + source-test, built with -t); run
// with `make test`. Each (:test) function returns true to pass.

const STILL = 0;    // movement score of a motionless second
const MOVING = 200; // well over MOVEMENT_THRESHOLD

// Feeds `seconds` identical seconds; true if sleep was detected during them.
function feed(detector as SleepDetector, seconds as Number, movement as Number, hr as Number?) as Boolean {
  var detected = false;
  for (var i = 0; i < seconds; i++) {
    if (detector.addSecond(movement, hr)) {
      detected = true;
    }
  }
  return detected;
}

// --- SleepDetector -----------------------------------------------------------

(:test)
function stillnessWithHeartRateDipDetectsSleep(logger as Test.Logger) as Boolean {
  var d = new SleepDetector();
  // 5 min still at 70 bpm: minutes 2-5 set the baseline, no dip yet.
  if (feed(d, 300, STILL, 70)) { return false; }
  // Then 64 bpm (6 below, over the 3-bpm dip). At 420 s the 5-min window
  // is 6 epochs at 70 + 4 at 64: integer mean 67, exactly baseline - 3.
  if (feed(d, 119, STILL, 64)) { return false; }
  return feed(d, 1, STILL, 64) && d.isAsleep();
}

(:test)
function restlessStartDoesNotInflateTheBaseline(logger as Test.Logger) as Boolean {
  var d = new SleepDetector();
  // 2 min fidgeting with heart rate up at 90, then still at a steady 70.
  // Only still minutes count toward the baseline, so it's 70 and there is
  // no dip: detection waits for the full 10 minutes of stillness.
  feed(d, 120, MOVING, 90);
  if (feed(d, 599, STILL, 70)) { return false; }
  return feed(d, 1, STILL, 70);
}

(:test)
function stillnessWithoutDipWaitsTenMinutes(logger as Test.Logger) as Boolean {
  var d = new SleepDetector();
  if (feed(d, 599, STILL, 70)) { return false; }
  return feed(d, 1, STILL, 70);
}

(:test)
function noHeartRateFallsBackToStillnessOnly(logger as Test.Logger) as Boolean {
  var d = new SleepDetector();
  if (feed(d, 599, STILL, null)) { return false; }
  return feed(d, 1, STILL, null);
}

(:test)
function movementRestartsTheWait(logger as Test.Logger) as Boolean {
  var d = new SleepDetector();
  feed(d, 540, STILL, 70);   // 9 min still
  feed(d, 30, MOVING, 70);   // roll over: one moving epoch
  // Needs a fresh 10 min of stillness now, not one more minute.
  if (feed(d, 570, STILL, 70)) { return false; }
  return feed(d, 30, STILL, 70);
}

(:test)
function aTwitchDoesNotCountAsMoving(logger as Test.Logger) as Boolean {
  var d = new SleepDetector();
  // Each epoch: 2 twitchy seconds (the tolerated maximum) + 28 still.
  for (var epoch = 0; epoch < 20; epoch++) {
    feed(d, 2, MOVING, 70);
    feed(d, 28, STILL, 70);
  }
  return d.isAsleep();
}

(:test)
function detectionFiresOnlyOnce(logger as Test.Logger) as Boolean {
  var d = new SleepDetector();
  feed(d, 600, STILL, null);
  return d.isAsleep() && !feed(d, 600, STILL, null);
}

(:test)
function hrDropHasAFloor(logger as Test.Logger) as Boolean {
  return hrDrop(50) == 3 && hrDrop(100) == 4;
}

// --- NapData helpers -----------------------------------------------------------

(:test)
function napStepIsFineThenCoarseAndClamped(logger as Test.Logger) as Boolean {
  return napStep(20, 1) == 21
    && napStep(29, 1) == 30
    && napStep(30, 1) == 35
    && napStep(35, -1) == 30
    && napStep(30, -1) == 29
    && napStep(90, 1) == 90
    && napStep(10, -1) == 10;
}

(:test)
function wakeDelaySubtractsTheOnsetBackdate(logger as Test.Logger) as Boolean {
  return wakeDelaySeconds(20) == 900 && wakeDelaySeconds(10) == 300;
}

(:test)
function minutesLeftRoundsUp(logger as Test.Logger) as Boolean {
  return minutesLeft(900) == 15 && minutesLeft(841) == 15
    && minutesLeft(840) == 14 && minutesLeft(1) == 1
    && minutesLeft(0) == 0 && minutesLeft(-3) == 0;
}

(:test)
function alarmRampsUpThenHolds(logger as Test.Logger) as Boolean {
  return alarmStrength(0) == 30 && alarmStrength(1) == 50
    && alarmStrength(3) == 100 && alarmStrength(30) == 100;
}

(:test)
function movementIsTheShiftOfTheMeanVector(logger as Test.Logger) as Boolean {
  var a = [meanOf([0, 10, 20] as Array<Number>), 1000, -5] as Array<Number>;
  var b = [40, 990, 5] as Array<Number>;
  return a[0] == 10 && accelMovement(a, b) == 30 + 10 + 10 && meanOf([] as Array<Number>) == 0;
}

(:test)
function freshDataHasTheDefaultNap(logger as Test.Logger) as Boolean {
  var data = new NapData();
  data.stepNapMinutes(1);
  return data.getNapMinutes() == NAP_DEFAULT_MINUTES + 1;
}
