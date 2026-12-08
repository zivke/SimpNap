import Toybox.Lang;
import Toybox.Test;

// Unit tests for NapLogic, the nap state machine. Time is a made-up
// millisecond counter; STILL / feed() come from SimpNapTest.mc.

// Ticks `logic` once a second for `seconds` seconds without heart rate,
// starting the second after `fromS`. Still unless `movement` is given.
// Returns the number of vibration pulses fired.
function runNap(logic as NapLogic, fromS as Number, seconds as Number) as Number {
  return runNapMoving(logic, fromS, seconds, STILL);
}

function runNapMoving(logic as NapLogic, fromS as Number, seconds as Number, movement as Number) as Number {
  var pulses = 0;
  for (var i = 1; i <= seconds; i++) {
    if (logic.tick((fromS + i) * 1000, movement, null) > 0) {
      pulses += 1;
    }
  }
  return pulses;
}

(:test)
function napStartsReadyAndWaitsAfterStart(logger as Test.Logger) as Boolean {
  var logic = new NapLogic();
  if (logic.getState() != STATE_READY) { return false; }
  logic.start(0, 20);
  return logic.getState() == STATE_WAITING;
}

(:test)
function countdownRunsFromBackdatedOnset(logger as Test.Logger) as Boolean {
  var logic = new NapLogic();
  logic.start(0, 20);
  // No heart rate: the 10-minute stillness rule detects sleep at 600 s.
  runNap(logic, 0, 599);
  if (logic.getState() != STATE_WAITING) { return false; }
  runNap(logic, 599, 1);
  if (logic.getState() != STATE_ASLEEP) { return false; }
  // 20-min nap, onset 5 min back: 15 min left.
  return logic.remainingSeconds(600 * 1000) == 900;
}

(:test)
function alarmGoesOffWhenCountdownEnds(logger as Test.Logger) as Boolean {
  var logic = new NapLogic();
  logic.start(0, 20);
  runNap(logic, 0, 600);           // asleep at 600 s
  if (runNap(logic, 600, 899) != 0) { return false; }
  if (logic.getState() != STATE_ASLEEP) { return false; }
  // At 1500 s: alarm, first pulse on the same tick.
  return runNap(logic, 1499, 1) == 1 && logic.getState() == STATE_ALARM;
}

(:test)
function alarmPulsesEveryTenSecondsThenGivesUp(logger as Test.Logger) as Boolean {
  var logic = new NapLogic();
  logic.start(0, 10);
  runNap(logic, 0, 600);           // asleep at 600 s, alarm at 900 s
  var pulses = runNap(logic, 600, 300 + ALARM_MAX_SECONDS + 60);
  return pulses == ALARM_MAX_SECONDS / ALARM_PULSE_SECONDS
    && logic.alarmFinished()
    && logic.getState() == STATE_ALARM;
}

(:test)
function stopAlwaysReturnsToReady(logger as Test.Logger) as Boolean {
  var logic = new NapLogic();
  logic.start(0, 20);
  runNap(logic, 0, 30);
  logic.stop();
  if (logic.getState() != STATE_READY) { return false; }
  // A stopped nap ignores ticks.
  return runNap(logic, 30, 1200) == 0 && logic.getState() == STATE_READY;
}

(:test)
function restlessSleeperStillGetsAnAlarm(logger as Test.Logger) as Boolean {
  var logic = new NapLogic();
  logic.start(0, 20);
  // Moving the whole time: the detector never fires.
  runNapMoving(logic, 0, MAX_WAIT_SECONDS - 1, MOVING);
  if (logic.getState() != STATE_WAITING) { return false; }
  runNapMoving(logic, MAX_WAIT_SECONDS - 1, 1, MOVING);
  return logic.getState() == STATE_ASLEEP
    && logic.remainingSeconds(MAX_WAIT_SECONDS * 1000) == wakeDelaySeconds(20);
}

(:test)
function cancellingNeedsTwoBackPressesWithinThreeSeconds(logger as Test.Logger) as Boolean {
  var logic = new NapLogic();
  logic.start(0, 20);
  // One press arms, and the nap goes on.
  if (logic.requestCancel(10000)) { return false; }
  if (!logic.isCancelArmed(12999) || logic.getState() != STATE_WAITING) { return false; }
  // Too late for the second press: it re-arms instead of cancelling.
  if (logic.isCancelArmed(13000) || logic.requestCancel(13000)) { return false; }
  // Second press in time: cancelled.
  return logic.requestCancel(14000) && logic.getState() == STATE_READY
    && !logic.isCancelArmed(14000);
}

(:test)
function countdownSurvivesTimerRollover(logger as Test.Logger) as Boolean {
  // The millisecond timer wraps to negative 700 s after this nap starts, so
  // the wake deadline (at 1500 s) is computed past the wrap.
  var base = 0x7FFFFFFF - 700000;
  var logic = new NapLogic();
  logic.start(base, 20);
  for (var i = 1; i <= 1499; i++) {
    logic.tick(base + i * 1000, STILL, null);
    if (i >= 600 && logic.getState() != STATE_ASLEEP) { return false; }
  }
  if (logic.remainingSeconds(base + 1499 * 1000) != 1) { return false; }
  logic.tick(base + 1500 * 1000, STILL, null);
  return logic.getState() == STATE_ALARM;
}
