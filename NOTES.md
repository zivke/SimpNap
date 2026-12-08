# TODO

## Needs real hardware (Instinct 2)

- **Not yet compiled.** Written without the SDK at hand. Checked by hand
  against the API docs (Attention tones and `vibrate`, Sensor listener
  options and exceptions, `getSubscreen`, `setClockHandPosition`,
  DeviceSettings fields), but the first `make build` / `make test` may still
  turn up Strict type-check nits — most likely the
  `registerSensorDataListener` options dictionary and the typed locals in
  `SimpNapView.onUpdate`.
- **Collect real nap logs** (debug builds only, see `source/NapLog.mc`):
  1. `make build` (a debug build — `make release` logs nothing).
  2. Watch on USB: copy `bin/SimpNap.prg` to `GARMIN/APPS/`, and create an
     empty `GARMIN/APPS/LOGS/SimpNap.TXT` — `System.println` only writes to
     a log file that already exists.
  3. Nap. Note roughly when you think you fell asleep and woke up.
  4. Copy `SimpNap.TXT` back. One `epoch` line per 30 s: moving seconds,
     max movement score, mean HR, still run, baseline. Compare against
     your notes.
  The device caps the log size and may roll it over — clear it between naps.
- **Tune the detector** (`source/SleepDetector.mc`, constants at the top):
  - `MOVEMENT_THRESHOLD` (40 mg) — log per-second movement scores while
    lying still vs. fidgeting, set it between the two.
  - `hrDrop()` (4%, min 3 bpm) and the baseline (first 4 still minutes
    after minute 1).
  - `CONFIRM_EPOCHS` / `STILL_ONLY_EPOCHS` (5 / 10 min).
- Check a watch app stays in the foreground for a full 30–90 min nap on the
  Instinct 2 (no fall-back to the watch face), and that the 1-second timer
  keeps ticking with the screen idle.
- Check heart rate actually arrives through `Sensor.Info.heartRate` in a
  watch app on the Instinct 2 (enabled as `SENSOR_ONBOARD_HEARTRATE`).
- Feel the alarm ramp (10/25/50/75/100%): is 10% noticeable at all? Is the
  ramp gentle enough?
- Check the sub-screen circle position via `getSubscreen()` matches
  SimpScore's hand-tuned (144, 31) r35 on the Instinct 2.

## Parked

- HRV (beat-to-beat intervals rise at sleep onset) as a third signal —
  more accurate, more code and battery. Revisit if HR + movement misfires.
- Persisting an in-progress nap across an app exit. Deliberately not done:
  leaving the app ends the nap.

# Lessons carried over from SimpScore

- No launcher `:icon` on sub-screen devices (glitched on a real Instinct 2) —
  not relevant here (no Menu2), keep it in mind if a menu is ever added.
- Let the system position any Menu2 title; custom titles overlapped the
  Instinct sub-screen on hardware.
- Hybrids (Instinct Crossover): park the hands *and* move big text off the
  fixed hub.
- instinct3amoled reports a round shape but has a sub-screen: key on
  `getSubscreen()`, never on screen shape.
- No Storage writes on the button path: flash writes caused input lag.
